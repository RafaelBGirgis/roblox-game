"""The Weeping Fen: the Weeping One, who kneels at the pool and holds his tears in his hands; willows and reeds, the work of
the clay diggers and healers, and what older giants and the first people left behind."""
# set: WorldFen
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree

import model as K
from model import *
from model import _from, _noise
from downs import dig, ellipsoid, limb, melt, skin_of, thinned

ROUGH = "SleeperBody SleeperHead StoneFoot Tower Bowl Listener".split()  # rough stone in the game (Plaster), the rest is smooth

RUNE = "#7fe6f2"
STONE, STONE_TOP, STONE_LOW = "#b3a58b", "#cfc2a4", "#7f745f"
DAMP, DAMP_TOP, DAMP_LOW = "#66803c", "#8fa04c", "#43592f"  # moss that has had a thousand years of rain
THATCH, THATCH_TOP, THATCH_LOW = "#9c8350", "#bfa66c", "#665334"
TIMBER, TIMBER_LOW, BOARD = "#5f4833", "#3b2d22", "#8b7355"
CLAY, CLAY_LOW = "#a9684a", "#74452f"
TAU = 2 * math.pi
WATER, EMBER = "#dcebe6", "#ff8a3c"


# ---- helpers


def _patch(bm):
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    out = Mesh([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


def fitted(m, parts, voxel, size, each=22, core=90, deep=0.16, gap=0.05, bulge=0.05, seed=0, mossy=0.62, colour=STONE, top=STONE_TOP, low=STONE_LOW, joint="#4b4a35", moss=None, under=None):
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
    m.add(below, joint, tris=core, top=under or DAMP, sharp=80)
    whole = paint(merged(*patches), colour, top=top, low=low, moss=moss or DAMP_TOP, joint=np.concatenate(sunk) ** 1.5 * 0.55, mossy=mossy, sharp=48, seed=seed)
    mean, at = len(whole.V) / len(patches), 0
    for patch in patches:
        n = len(patch.V)
        patch.C, patch.S = whole.C[at : at + n] * rng.uniform(0.94, 1.06), whole.S[at : at + n]
        at += n
        m.parts.append(lighter(patch, max(8, int(each * (n / mean) ** 0.6))))
    return skin


def capsule(points, radii, count=9, sides=14):
    P_ = curve(points, count)
    r = np.interp(np.linspace(0, 1, count), np.linspace(0, 1, len(radii)), radii)
    return merged(tube(P_, r, sides), ball(P_[0], r[0], 2), ball(P_[-1], r[-1], 2))


def onto(tree, x, z, lift=0.0, start=200):
    """Where a line from the front (+Y) meets the skin"""
    hit = tree.ray_cast(Vector((x, start, z)), Vector((0, -1, 0)))
    return None if hit[0] is None else np.array(hit[0]) + np.array(hit[1]) * lift


def tree_of(mesh):
    return BVHTree.FromPolygons(mesh.V.tolist(), mesh.T.tolist())


ROUND = [(0.45 * math.sin(a), 1.1 + 0.45 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 9)]
SIGNS = [  # each a few strokes in a field 1 wide and 1.6 high; signs of rain and sleep, no letters
    [[(-0.5, 1.5), (0, 1.1), (0.5, 1.5)], [(-0.5, 1.0), (0, 0.6), (0.5, 1.0)], [(-0.5, 0.5), (0, 0.1), (0.5, 0.5)]],
    [ROUND[1:8], [(-0.5, 0.35), (-0.17, 0.05), (0.17, 0.35), (0.5, 0.05)]],
    [[(0, 1.6), (0.42, 0.75), (0, 0.35), (-0.42, 0.75), (0, 1.6)], [(-0.5, 0), (0.5, 0)]],
    [ROUND, [(0, 1.18), (0, 1.02)]],
    [[(-0.5, 1.3), (-0.17, 1.6), (0.17, 1.3), (0.5, 1.6)], [(0, 1.15), (0, 0)], [(-0.4, 0.6), (-0.4, 0.1)], [(0.4, 0.6), (0.4, 0.1)]],
    [[(0, 0), (0.45, 0.8), (0, 1.6), (-0.45, 0.8), (0, 0)]],
]


def rune(m, tree, at, size, sign, turn=0.0, wide=0.6, lift=0.15):
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    for stroke in SIGNS[sign % len(SIGNS)]:
        pts = []
        for (a, b), (d, e) in zip(stroke, stroke[1:]):
            for t in np.linspace(0, 1, 3 if math.hypot(d - a, e - b) * size > 5 else 2):
                x, z = (a + (d - a) * t) * size, (b + (e - b) * t - 0.8) * size
                p = onto(tree, at[0] + x * c - z * s, at[1] + x * s + z * c, lift)
                if p is not None and (not pts or np.linalg.norm(p - pts[-1]) > 0.05):
                    pts.append(p)
        if len(pts) > 1:
            m.glow(tube(pts, wide, 3, False), RUNE)


def pelt(m, skin, least, thick, tris, seed, keep=None, tear=0.4):
    """Moss and grass that has grown over whatever looks up: a lifted, torn piece of the skin itself"""
    skin = fused([skin], 3.0, 3)
    N = skin.normals()
    n = K._noise(skin.V, 17, seed) + 0.6 * K._noise(skin.V, 6, seed + 1)
    want = N[:, 2] + tear * n - least
    if keep is not None:
        want = np.where(keep(skin.V), want, -1)
    T = skin.T[(want[skin.T] > 0).all(1)]
    used, index = np.unique(T, return_inverse=True)
    lift = np.clip(want[used] * 6, -0.2, 1)[:, None] * thick
    me = Mesh(skin.V[used] + N[used] * (lift - 0.2) - (0, 0, 0.2), index.reshape(-1, 3))
    me = lighter(me, tris)
    me = paint(me, DAMP, top=DAMP_TOP, low=DAMP_LOW, patchy=0.5, seed=seed, sharp=80)
    m.add(me)


# ---- the Weeping One


def face_field(X):
    """How far each place is from the skin of his head, round 0,0,0, the face to +Y: the brow drawn up in the middle by sorrow, the lids
    closed and heavy, the corners of the mouth low"""
    M = X * (1, 1, 1)
    M[..., 0] = np.abs(M[..., 0])
    d = ellipsoid(X, (0, -5, 7), (29, 27, 25))
    d = melt(d, ellipsoid(X, (0, 3, -10), (25, 21, 23)), 10)
    d = melt(d, ellipsoid(X, (0, 7, 17), (22, 17, 13)), 7)  # the forehead
    d = melt(d, limb(M, (0, 10, -28), (19, 1, -16), 6.5, 6.5), 7)  # the jaw
    d = melt(d, limb(M, (0, 22.0, 15.5), (5, 24.6, 15.8), 3.6, 4.4), 3)  # the brow, falling to the outside
    d = melt(d, limb(M, (5, 24.6, 15.8), (18, 20.6, 10.4), 4.4, 4.2), 3)
    d = melt(d, limb(M, (18, 20.6, 10.4), (26, 8, 4.0), 4.2, 2.6), 3)
    socket = M @ rotation(0, 14, 0)
    d = dig(d, ellipsoid(socket, (12.0, 25, 7.2), (10.2, 11, 6.6)), 3)
    d = melt(d, ellipsoid(socket, (12.4, 13.6, 5.0), (9.6, 7.0, 5.8)), 0.7)  # the lids
    d = melt(d, limb(M, (6.0, 19.0, -5.4), (17.5, 14.6, -6.6), 2.0, 2.4), 2)  # a fold under each eye
    d = melt(d, limb(M, (15, 14.5, -9), (22, 8, -4.5), 5.0, 4.6), 6)  # the cheekbone
    d = dig(d, ellipsoid(M, (19, 20, -19), (6.5, 9, 9)), 8)
    d = melt(d, limb(X, (0, 24, 14), (0, 32.0, -8.4), 3.1, 4.3), 3)  # the nose
    d = melt(d, ellipsoid(M, (4.4, 26.6, -9.8), (3.5, 5, 3)), 2)
    d = melt(d, ellipsoid(X, (0, 14.5, -20), (12.5, 9.5, 8.5)), 7)
    d = melt(d, limb(M, (0, 24.0, -18.0), (10.2, 18.8, -21.4), 2.9, 1.4), 1.2)  # the mouth
    d = melt(d, limb(M, (0, 23.4, -24.2), (8.4, 18.8, -23.8), 3.1, 1.5), 1.1)
    d = dig(d, ellipsoid(X, (0, 26, -28.6), (7.5, 5.5, 2)), 1.8)
    d = melt(d, ellipsoid(X, (0, 15.5, -32.5), (10, 8, 5)), 3)
    return melt(d, ellipsoid(M, (30.5, -4, 0), (4, 8.5, 12)), 2.5)


def face_skin():
    if not hasattr(face_skin, "known"):
        face_skin.known = skin_of(face_field, (-40, -36, -42), (40, 42, 38), 1.0)
    return face_skin.known


HEAD_AT, HEAD_TURN, HEAD_SIZE = np.array((2.0, 32.0, 126.0)), (-25, 7, -5), 1.16
ARMS = [([(s * 62, -6, 101), (s * 78, 14, 78), (s * 71, 38, 58)], [(s * 71, 38, 58), (s * 50, 60, 55), (s * 27, 70, 53)]) for s in (1, -1)]


def seated(p):
    """A place on his head in his own axes: the middle of the head is 0,0,0 before it is bowed"""
    return rotation(*HEAD_TURN) @ (np.asarray(p, float) * HEAD_SIZE) + HEAD_AT


def torso_parts():
    parts = [
        rock((0, -28, 26), (118, 84, 68), 1, cuts=20),
        rock((0, -28, 62), (98, 74, 66), 2, cuts=20),
        rock((0, -20, 94), (114, 70, 54), 3, cuts=20),
        rock((0, 4, 106), (56, 52, 40), 5),
    ]
    for s in (-1, 1):
        parts.append(rock((s * 56, -9, 100), (52, 54, 48), 6 + s, cuts=16))
    return parts


def leg_parts(s):
    """He kneels: the thigh comes forward to the knee, the shin lies under it"""
    return [
        capsule([(s * 27, -16, 26), (s * 38, 28, 30), (s * 44, 62, 22)], [29, 25, 21]),
        rock((s * 44, 72, 13), (46, 46, 50), 9 + s, cuts=14),
        rock((s * 47, 6, 2), (44, 120, 30), 12 + s, cuts=14),
    ]


def skins():
    """The whole of him but his face, for runes and for water to run over"""
    return [fused(torso_parts(), 2.6, 2)] + [fused(leg_parts(s), 2.6, 2) for s in (-1, 1)] + [fused([capsule(a, [20, 17, 15]), capsule(b, [15, 13.5, 11])], 2.2, 2) for a, b in ARMS]


def SleeperBody(m):
    """The Weeping One without his head: 170 wide, he kneels with his hands cupped in his lap"""
    look = dict(gap=0.035, bulge=0.045)
    done = [fitted(m, torso_parts(), 2.6, 39, each=14, core=84, deep=0.1, seed=3, mossy=0.55, **look)]
    for p in m.parts:  # under his chin and in his lap it is dark and wet
        lap = np.clip((p.V[:, 1] + 24) / 24, 0, 1) * np.clip((92 - p.V[:, 2]) / 26, 0, 1) * np.clip((56 - np.abs(p.V[:, 0])) / 14, 0, 1)
        p.C *= 1 - 0.55 * lap[:, None] * (1, 0.88, 0.92)
    for i, s in enumerate((-1, 1)):
        done.append(fitted(m, leg_parts(s), 2.4, 40, each=13, core=40, deep=0.1, seed=21 + i, mossy=0.6, **look))
    for i, (upper, fore) in enumerate(ARMS):
        done.append(fitted(m, [capsule(upper, [20, 17, 15])], 2.0, 29, each=15, core=30, deep=0.11, seed=30 + i, mossy=0.7, **look))
        done.append(fitted(m, [capsule(fore, [15, 13.5, 11])], 1.8, 25, each=15, core=26, deep=0.11, seed=35 + i, mossy=0.75, **look))
    for part in m.parts:  # the wet line at his knees
        wet = np.clip((9 - part.V[:, 2]) / 8, 0, 1) * np.clip((part.V[:, 1] - 45) / 20, 0, 1)
        part.C *= (1 - 0.5 * wet)[:, None]
    for s in (-1, 1):  # cupped hands: the palms, four fingers that come up in front, the thumbs along the rim
        palm = rock((s * 14.5, 74, 46), (31, 40, 19), 40 + s, cuts=12)
        inside = np.exp(-((palm.V[:, 0] / 17) ** 2 + ((palm.V[:, 1] - 76) / 17) ** 2) ** 2) * (palm.V[:, 2] > 46)
        palm.V[:, 2] -= 7 * inside
        m.add(palm, STONE, tris=64, top=STONE_TOP, low=STONE_LOW, sharp=50, seed=s)
        for k, long in enumerate((0.92, 1.05, 1.0, 0.84)):
            x = s * (5.6 + k * 7.0)
            line = [(x, 86, 43), (x * 0.97, 86 + 11 * long, 43), (x * 0.92, 86 + 18 * long, 49), (x * 0.86, 86 + 17 * long, 57)]
            m.add(rough_(tube(line, [4.2, 4.3, 3.9, 2.4], 6), 5, 0.4, k), STONE, top=STONE_TOP, low=STONE_LOW, sharp=50, seed=k, patchy=0.2)
        line = [(s * 31, 66, 53), (s * 30, 78, 57), (s * 25, 90, 58), (s * 20, 97, 58)]
        m.add(rough_(tube(line, [5.6, 5.4, 4.6, 2.6], 6), 5, 0.4, s), STONE, top=STONE_TOP, low=STONE_LOW, sharp=50, patchy=0.2)
    pelt(m, done[0], 0.45, 3.2, 190, 7)
    for i in (1, 2):
        pelt(m, done[i], 0.62, 2.0, 70, 30 + i)
    m.shaded, m.reach = 0.55, 26
    m.tris = 9000


def strands(m, tree, seed):
    """Beards of moss that hang from the sides of his head"""
    rng = np.random.default_rng(seed)
    for s in (-1, 1):
        for k in range(6):
            hit = tree.ray_cast(Vector((HEAD_AT[0] + s * 90, HEAD_AT[1] - 26 + k * 5.6, HEAD_AT[2] + 19 - 0.5 * k + rng.uniform(-3, 3))), Vector((-s, 0, 0)))
            if hit[0] is None:
                continue
            p, long = np.array(hit[0]), rng.uniform(16, 32) * (1 - k / 9)
            m.add(tube([p + (-s * 1.2, 0, 3), p + (s * 1.6, 0, 0), p + (s * 1.9, 0.3, -long * 0.5), p + (s * 1.0, 0, -long)], [1.8, 2.8, 2.2, 0.2], 3), DAMP, top=DAMP_TOP, low=DAMP_LOW, patchy=0.4, seed=k, sharp=80)


def bowed(mesh):
    return mesh.moved(HEAD_AT, HEAD_TURN, HEAD_SIZE)


def SleeperHead(m):
    """His bowed head, eyes closed"""
    plain = face_skin()
    P = plain.V
    hewn, joint = stones(plain, 21, crack=0.06, bulge=0.02, seed=6)
    front = np.clip((P[:, 1] - 10) / 7, 0, 1) * np.clip((23 - np.abs(P[:, 0])) / 5, 0, 1) * np.clip((25 - P[:, 2]) / 4, 0, 1)
    hewn.V = P + (hewn.V - P) * (1 - front)[:, None]
    face = bowed(plain)
    skin = paint(bowed(hewn), STONE, top=STONE_TOP, low="#97896f", moss=DAMP_TOP, joint=joint * (1 - 0.8 * front), mossy=0.86, sharp=38, patchy=0.3, seed=4)
    run = np.clip(_noise(P * (1, 1, 0.12), 4.5, 9) * 2.2, 0, 1) * 0.25
    skin.C *= (1 - run)[:, None]
    X = np.abs(P) * (1, 0, 0) + P * (0, 1, 1)
    socket = np.clip(1.5 - 1.5 * np.linalg.norm((X - (12.5, 19, 7.5)) / (12, 9, 5.4), axis=1), 0, 1)
    wet = np.exp(-(((X[:, 0] - 13.5) / 4.0) ** 2)) * (P[:, 2] < -2) * (P[:, 1] > 5)  # where the tears go
    skin.C *= ((1 - 0.6 * socket) * (1 - 0.4 * wet))[:, None]
    m.parts.append(thinned(skin, 820, 0.05 + 0.95 * np.clip((14 - P[:, 1]) / 8, 0, 1)))
    ft = tree_of(plain)
    for s in (-1, 1):  # the lids meet in one dark line, low at the outside
        pts = [onto(ft, s * (12.6 + 8.6 * u), 0.6 - 2.0 * (1 - u * u) - 2.0 * u, 0.0) for u in np.linspace(-1, 1, 6)]
        m.add(bowed(tube(pts, [0.2, 0.8, 1.0, 1.0, 0.8, 0.2], 3, False)), "#352d24", patchy=0, sharp=88)
    pts = [onto(ft, 9.8 * u, -21.2 - 1.6 * u * u, 0.35) for u in np.linspace(-1, 1, 6)]
    m.add(bowed(tube(pts, [0.2, 0.75, 0.9, 0.9, 0.75, 0.2], 3, False)), "#352d24", patchy=0, sharp=88)
    crack = [onto(ft, x, z, 0.0) for x, z in ((-20, -5), (-17, -12), (-20.5, -18), (-16, -26))]
    m.add(bowed(tube(crack, [0.1, 0.6, 0.6, 0.1], 3, False)), CRACK, patchy=0, sharp=88)
    strands(m, tree_of(face), 5)
    back = rotation(*HEAD_TURN)
    pelt(m, face, 0.6, 3.0, 190, 12, keep=lambda V: (((V - HEAD_AT) @ back)[:, 2] > 17 * HEAD_SIZE) | (((V - HEAD_AT) @ back)[:, 1] < -6))
    m.shaded, m.reach = 0.55, 26
    m.tris = 9000


def SleeperRune0(m):
    """On his brow"""
    q = seated((0, 28, 25.5))
    rune(m, tree_of(bowed(face_skin())), (q[0], q[2]), 7.5, 5, 7, 0.8, 0.7)


def _column(m, x, heights, signs, size=9, lift=1.5):
    tree = tree_of(merged(*skins()))
    for z, sign in zip(heights, signs):
        rune(m, tree, (x, z), size, sign, 0, 0.8, lift)


def SleeperRune1(m):
    _column(m, 76, (96, 81, 66), (0, 1, 2), 8)


def SleeperRune2(m):
    _column(m, -76, (96, 81, 66), (3, 4, 2), 8)


def SleeperRune3(m):
    _column(m, 44, (22,), (4,), 15, 2.4)
    _column(m, -44, (22,), (1,), 15, 2.4)


POOL = 57.5  # height of the water in his hands


def SleeperTears(m):
    """From his eyes into his hands, and over the tips of his fingers into the pool; water, seen through in the game"""
    ft = tree_of(bowed(face_skin()))
    for s in (-1, 1):
        a = seated((s * 13.4, 24, -2.6))
        pts, front = [], -99
        for z in np.linspace(a[2], a[2] - 30, 12):  # down the cheek
            p = onto(ft, a[0], z, 0.7)
            if p is None or p[1] < front - 4:
                break
            front = max(front, p[1])
            pts.append((a[0] - s * 0.1 * (a[2] - z), front + 0.3, z))
        x, y, z = pts[-1]
        pts = pts[::4] + [(x, y + 1.5, z), (x - s * 1, y + 3, z - 14), (x - s * 3, y + 5, POOL - 5)]
        line = curve(pts, 7)
        t = tube(line, np.interp(np.linspace(0, 1, 7), [0, 0.2, 0.6, 1], [0.5, 1.6, 1.8, 2.6]), 5, False)
        m.add(t, WATER, patchy=0.05, sharp=88)
    m.add(lathe([(0, 0), (17, 0), (0, 0.5)], (0, 79, POOL - 3), 10), "#a9d6d0", sharp=80, patchy=0.05)
    # over the fingertips: thin sheets that fall in strands and grow wider below
    for x, w, k in ((0, 3.4, 0), (-6.4, 1.7, 1), (6.0, 2.2, 2), (-11.5, 0.9, 3)):
        line = curve([(x * 0.8, 95, POOL - 3), (x, 104, POOL + 0.2), (x * 1.05, 108.5, POOL - 7), (x * 1.1 + 0.6 * math.sin(k), 111, 32), (x * 1.0, 112.5, 12), (x * 1.05, 113, -5)], 7)
        flat = tube(line - (0, 0, 0), np.interp(np.linspace(0, 1, 7), [0, 0.18, 0.6, 1], [w * 0.5, w * 0.8, w, w * 1.6]), 5, False)
        mid = np.repeat(line, 5, 0)
        flat.V[:, 1] = mid[:, 1] + (flat.V[:, 1] - mid[:, 1]) * 0.45
        m.add(flat, WATER, patchy=0.05, sharp=88)
    m.shaded = 0.0
    m.tris = 900


# ---- what is made of wood, reed and clay


def bar(m, a, b, r=0.28, colour=TIMBER, low=TIMBER_LOW):
    """A squared timber from a to b, 12 triangles"""
    m.add(tube([a, b], [r * 1.3, r * 1.2], 4), colour, low=low, sharp=30, patchy=0.1)


def reedroof(long, wide, high, over=1.7, sag=0.35, seed=0, n=7, k=4):
    """A hipped roof of reed, thick at the eaves, ridge along X"""
    V, T = [], []
    for lay, thick in ((0, 0.0), (1, -0.95)):
        for side in (-1, 1):
            for j in range(k):
                v = j / (k - 1)
                for i in range(n):
                    u = i / (n - 1) * 2 - 1
                    reach = (long / 2 + over) * (0.62 + 0.38 * v)
                    z = high * (1 - v) ** 0.92 - sag * math.sin(math.pi * v) - 0.25 * (1 - u * u) * (1 - v)
                    V.append((u * reach, side * v * (wide / 2 + over), z + thick))

    def at(lay, side, j, i):
        return lay * 2 * n * k + side * n * k + j * n + i

    def quad(q, flip):
        q = q[::-1] if flip else q
        T.extend([(q[0], q[1], q[2]), (q[0], q[2], q[3])])

    for side in (0, 1):
        for j in range(k - 1):
            for i in range(n - 1):
                quad([at(0, side, j, i), at(0, side, j, i + 1), at(0, side, j + 1, i + 1), at(0, side, j + 1, i)], side == 1)
        for i in range(n - 1):  # the thick rim at the eaves, and what one sees from below
            quad([at(0, side, k - 1, i), at(0, side, k - 1, i + 1), at(1, side, k - 1, i + 1), at(1, side, k - 1, i)], side == 1)
            quad([at(1, side, k - 1, i), at(1, side, k - 1, i + 1), at(1, side, 1, i + 1), at(1, side, 1, i)], side == 1)
    for i in (0, n - 1):  # the hips
        for j in range(k - 1):
            quad([at(0, 0, j, i), at(0, 1, j, i), at(0, 1, j + 1, i), at(0, 0, j + 1, i)], i != 0)
        quad([at(0, 0, k - 1, i), at(0, 1, k - 1, i), at(1, 1, k - 1, i), at(1, 0, k - 1, i)], i != 0)
    return rough_(Mesh(V, T), 1.6, 0.22, seed)


def HerbRack(m):
    """Herbs hung to dry on a line under a little roof of reed, and a basket. 13 wide along X"""
    for s in (-1, 1):
        bar(m, (s * 6, 0, -0.8), (s * 6.2, 0, 6.6), 0.26)
    bar(m, (-6.2, 0, 5.1), (6.2, 0, 5.1), 0.1)
    slope = box((0, -0.2, 6.9), (14.4, 3.6, 0.55), 0.12, (16, 0, 0))
    m.add(slope, THATCH, top=THATCH_TOP, low=THATCH_LOW, patchy=0.3, sharp=50)
    rng = np.random.default_rng(3)
    for i in range(7):
        long, x = rng.uniform(1.6, 2.6), -5.3 + i * 1.76
        m.add(lathe([(0, -long), (0.55, -long * 0.75), (0, 0)], (x, 0, 5.1), 5), ("#73854a", "#8c7f9c", "#a08a4a")[i % 3], low="#4b5a35", patchy=0.1)
    m.add(lathe([(0, 0), (1.1, 0), (1.5, 1.4), (1.3, 1.4), (0, 1.0)], (3, 3, 0), 7), "#a88654", low="#6d5232")
    m.shaded = 0.4


def Kiln(m):
    """A clay kiln, 8 tall, its mouth to the front"""
    m.add(rough_(lathe([(0, -1), (4.6, -1), (4.6, 1.5), (3.9, 4.4), (2.0, 6.8), (1.1, 7.4), (1.1, 8.4), (0.7, 8.4), (0, 7.2)], sides=11), 2, 0.25, 1), "#9a7458", top="#b3906f", low="#5f4636", patchy=0.3, sharp=50)
    m.add(box((0, 4.2, 1.3), (2.6, 1.2, 3.0), 0.3), "#6d5241", sharp=30)
    m.glow(box((0, 4.72, 1.2), (1.4, 0.3, 1.7), 0), EMBER)


def BrickRack(m):
    """Bricks drying in rows under a reed roof; 14 long along X"""
    for x in (-6, 0, 6):
        bar(m, (x, -1.8, -0.6), (x, -1.8, 3.6), 0.18)
        bar(m, (x, 1.8, -0.6), (x, 1.8, 4.8), 0.18)
    m.add(box((0, 0, 4.7), (14, 5.6, 0.7), 0.15, (16, 0, 0)), THATCH, top=THATCH_TOP, low=THATCH_LOW, patchy=0.3, sharp=50)
    rng = np.random.default_rng(2)
    for lay in range(3):
        for i in range(5):
            m.add(box((-4.8 + i * 2.4, rng.uniform(-0.12, 0.12), 0.35 + lay * 0.74), (2.0, 2.2, 0.6), 0, (0, 0, rng.uniform(-3, 3))), CLAY if (i + lay) % 3 else "#bb7f5e", low=CLAY_LOW, patchy=0.15, seed=i, sharp=30)


def ClayLump(m):
    m.add(rough_(ball((0, 0, 0.6), (1.1, 1.0, 0.85), 1), 0.8, 0.12, 2), CLAY, top="#c08a66", low=CLAY_LOW, sharp=60)


def Bricks(m):
    """Six fresh bricks, 5 across"""
    for i in range(6):
        m.add(box((-1.6 + (i % 3) * 1.6, -1.3 + (i // 3) * 2.6, 0.45), (1.3, 2.3, 0.8), 0, (0, 0, (-4, 3, 6, 2, -5, -2)[i])), CLAY, top="#bb7f5e", low=CLAY_LOW, sharp=30, seed=i)


def Walk(m):
    """Planks on posts, 12 studs ahead from 0, their top at 0"""
    rng = np.random.default_rng(3)
    for i in range(9):
        y = (i + 0.5) * 12 / 9
        m.add(box((rng.uniform(-0.18, 0.18), y, -0.16 + rng.uniform(-0.05, 0.05)), (3.7, 1.14, 0.28), 0, (0, 0, rng.uniform(-3, 3))), BOARD, low=TIMBER, patchy=0.3, seed=i, sharp=20)
    for s in (-1, 1):
        for y in (0.5, 6.5):
            bar(m, (s * 1.75, y, -7.5), (s * 1.75, y, 1.5), 0.2)
    m.shaded = 0.3


def Punt(m):
    """A flat boat, 11 long, afloat at 0"""
    V, T = [], []
    ys = np.linspace(-5.5, 5.5, 6)
    for y in ys:
        t = abs(y) / 5.5
        w, z = 1.5 * (1 - 0.45 * t**2), 0.9 * t**3
        V += [(-w, y, z + 1.1), (-w * 0.8, y, z - 0.2), (w * 0.8, y, z - 0.2), (w, y, z + 1.1)]
    for i in range(5):
        for k in range(3):
            a = i * 4 + k
            T.append((a, a + 1, a + 5, a + 4))
    m.add(sheet(V, T, 0.2), "#6b5138", low=TIMBER_LOW, top="#8a6d4d", sharp=30, patchy=0.2)
    m.add(box((0, -2.5, 0.8), (2.4, 0.7, 0.15), 0), BOARD)
    bar(m, (0.9, -4.5, 1.2), (-0.6, 5.0, 1.5), 0.1, BOARD)


# ---- what grows


def willow(m, tall, seed, count, spread, lean=2.0, limbs=7):
    """A weeping willow: a leaning, furrowed trunk, arching limbs, and curtains of long leaves"""
    rng = np.random.default_rng(seed)
    stem = tube(curve([(0, 0, -2), (lean * 0.3, 0.6, tall * 0.2), (lean, 0, tall * 0.42), (lean * 1.2, -0.4, tall * 0.6)], 5), np.linspace(tall * 0.066, tall * 0.036, 5), 7)
    m.add(rough_(stem, 1.6, 0.5, seed), "#6a5a45", low="#42382b", moss=DAMP, mossy=0.5, sharp=50, patchy=0.3)
    for i in range(4):
        a = i * 1.6 + rng.uniform(-0.3, 0.3)
        o = np.array((math.cos(a), math.sin(a), 0))
        m.add(tube([o * tall * 0.04 + (0, 0, 2.2), o * tall * 0.15 + (0, 0, -1)], [1.1, 0.4], 4), "#5b4d3b", low="#3a3227")
    top = np.array((lean * 1.2, -0.4, tall * 0.56))
    leaf, sunny, deep = (linear(c) for c in ("#78874a", "#b5b765", "#3f5434"))
    lines = []
    for i in range(limbs):
        a = i * TAU / limbs + rng.uniform(-0.25, 0.25)
        o = np.array((math.cos(a), math.sin(a), 0))
        far, up = spread * rng.uniform(0.75, 1.05), tall * rng.uniform(0.32, 0.42)
        pts = curve([top, top + o * far * 0.35 + (0, 0, up * 0.75), top + o * far * 0.75 + (0, 0, up), top + o * far * 1.1 + (0, 0, up * 0.72)], 9)
        m.add(tube(pts[:7:3], [tall * 0.02, tall * 0.014, 0.15], 4, False), "#5f503d", low="#42382b")
        lines.append(pts)
    V, T, C = [], [], []
    for i in range(count):  # a curtain: a long folded ribbon that ends in points
        pts = lines[i % limbs]
        t = rng.uniform(1.2, 7.8) if i % 3 else rng.uniform(5.5, 8)
        at = pts[int(t)] + (pts[min(int(t) + 1, 8)] - pts[int(t)]) * (t % 1) + rng.normal(0, tall * 0.04, 3) * (1, 1, 0.3)
        o = at - top
        o[2] = 0
        o = o / max(np.linalg.norm(o), 1e-3)
        side = np.array((-o[1], o[0], 0)) * math.cos(0.4) + o * math.sin(rng.uniform(-0.5, 0.5))
        long = min(at[2] - rng.uniform(0.6, tall * 0.22), tall * rng.uniform(0.5, 0.85))
        light, w0 = np.clip(0.5 + rng.uniform(-0.35, 0.35), 0, 1), rng.uniform(0.028, 0.05) * tall
        rows = 3
        first = len(V)
        for j in range(rows + 1):
            u = j / rows
            mid = at + (0, 0, tall * 0.03) + o * (0.15 * long * math.sin(u * 2.4)) - (0, 0, long * u) + side * rng.uniform(-0.25, 0.25) * w0
            w = w0 * (0.55 if j == 0 else 1.05 - 0.55 * u) * rng.uniform(0.85, 1.15)
            g = np.clip(light + 0.35 * (1 - u) - 0.2, 0, 1)
            c = deep * (1 - g) + leaf * g + (sunny - leaf) * max(0, g - 0.45) * 1.3
            if j == rows:
                V += [mid - (0, 0, w0)]
                C += [c]
            else:
                V += [mid - side * w - o * 0.25 * w, mid + o * 0.45 * w, mid + side * w - o * 0.25 * w]
                C += [c * 0.72, c * 1.15, c * 0.8]
        for j in range(rows - 1):
            for k in (0, 1):
                a = first + j * 3 + k
                T += [(a, a + 3, a + 1), (a + 1, a + 3, a + 4)]
        a = first + (rows - 1) * 3
        T += [(a, a + 3, a + 1), (a + 1, a + 3, a + 2)]
    m.add(Mesh(np.array(V), T, np.clip(np.array(C), 0, 1), np.full(len(V), 60.0)))
    m.shaded = 0.0
    m.tris = 9000


def WillowOld(m):
    """38 tall"""
    willow(m, 38, 3, 72, 17)


def WillowYoung(m):
    """24 tall"""
    willow(m, 24, 7, 28, 9, -1.5, 5)


def ReedBed(m):
    """7 tall and 7 across, some with brown heads"""
    rng = np.random.default_rng(4)
    for i in range(24):
        a, r = i * 2.4, 3.4 * math.sqrt((i + 0.4) / 24)
        x, y, h = r * math.cos(a), r * math.sin(a), rng.uniform(3.2, 6.6)
        way = rng.uniform(0, TAU)
        d = np.array((math.cos(way), math.sin(way), 0))
        side = np.array((-d[1], d[0], 0)) * 0.17
        f, tip = np.array((x, y, -1.5)), np.array((x, y, h)) + d * h * rng.uniform(0.08, 0.3)
        knee = f * 0.4 + tip * 0.6 - d * h * 0.07
        dry = rng.random() < 0.35
        blade = Mesh([f - side, f + side, knee + side, knee - side, tip], [(0, 1, 2), (0, 2, 3), (3, 2, 4)])
        back = Mesh(blade.V, blade.T[:, ::-1])
        m.add(merged(blade, back), "#a19558" if dry else "#73834a", top="#c0b26c" if dry else "#a3aa5c", low="#4a5534", sharp=30)
        if i % 5 == 0:
            p = knee * 0.2 + tip * 0.8
            m.add(tube([p - (0, 0, 0.5), p + (0, 0, 0.7)], 0.17, 3), "#5f412c", patchy=0)
    m.shaded = 0.0


# ---- what older giants and the first people left


def Bowl(m):
    """A giant's drinking bowl of stone, 34 across and 7 high, cracked at the rim; its water is made in the game"""
    b = lathe([(0, -2), (13, -2), (16.5, 2.5), (17, 6.6), (14.6, 7.0), (13.4, 4.4), (0, 3.4)], sides=16)
    a = np.arctan2(b.V[:, 1], b.V[:, 0])
    b.V[:, 2] -= 2.2 * np.exp(-(((a - 0.9) / 0.25) ** 2)) * (b.V[:, 2] > 5)
    m.add(rough_(b, 6, 0.7, 2), STONE, top=STONE_TOP, low=STONE_LOW, moss=DAMP_TOP, mossy=0.9, sharp=40, patchy=0.25)
    for k in range(3):
        m.add(rock((17 * math.cos(2 + k * 1.9), 17 * math.sin(2 + k * 1.9), -0.4), (8, 7, 5), k, detail=2), STONE, tris=30, top=STONE_TOP, low=STONE_LOW, moss=DAMP_TOP, mossy=0.7, sharp=45)


def Listener(m):
    """A leaning stone, 17 high, with the ear of a giant on its side; its rune is a model of its own"""
    skin = _listener()
    m.add(skin, STONE, tris=190, top=STONE_TOP, low=STONE_LOW, moss=DAMP_TOP, mossy=0.6, sharp=36, patchy=0.25, seed=2)
    m.add(rock((3.2, 4.2, -0.2), (6, 5, 4), 6, detail=2), STONE, tris=26, top=STONE_TOP, low=STONE_LOW, moss=DAMP_TOP, mossy=0.6, sharp=45)
    m.shaded = 0.45


def _listener():
    return bent(rough_(fused([rock((0, 0, 7), (8.5, 6, 24), 3, cuts=16), rock((0.4, 0, 2), (11, 7.5, 9), 5)], 0.7, 2), 5, 0.4, 1), 1.8, 17)


def ListenerRune(m):
    rune(m, tree_of(_listener()), (0.9, 11.6), 3.3, 1, 0, 0.42)
    rune(m, tree_of(_listener()), (0.3, 5.9), 3.0, 2, 0, 0.42)


def StoneFoot(m):
    """One foot of an older giant, 34 long and 25 high, broken off above the ankle, toes to the front"""
    parts = [rock((0, -9, 13), (17, 18, 34), 1, cuts=14), rock((0, -9, 4), (19, 20, 14), 2), capsule([(0, -6, 9), (0, 5, 7), (0, 13, 4.5)], [8.5, 8, 6.5], 6, 10)]
    fitted(m, parts, 1.1, 11, each=13, core=90, deep=0.07, gap=0.02, bulge=0.05, seed=4, mossy=0.6)
    for i, (x, r, y) in enumerate(((-6.4, 3.4, 20), (-1.6, 2.8, 21), (2.4, 2.5, 20.2), (5.8, 2.2, 18.8), (8.6, 1.9, 17))):
        m.add(rock((x, y, r * 0.75), (r * 1.9, r * 2.8, r * 2), i, detail=2), STONE, tris=28, top=STONE_TOP, low=STONE_LOW, moss=DAMP_TOP, mossy=0.75, sharp=50, seed=i)
    m.tris = 900


def Tower(m):
    """The last tower of the first village: 34 high, leaning, broken at the top, half its windows under water"""
    lean = lambda me: Mesh(me.V, me.T, me.C, me.S).moved(turn=(0, 9, 0))
    n, V, T = 11, [], []
    rows = [(-6, 9.6), (0, 9.2), (8, 8.6), (16, 8.2), (24, 7.9), (30, 7.9)]
    for z, r in rows:
        for i in range(n):
            a = i * TAU / n
            high = z if z < 24 else z - (7.5 * max(0, math.cos(a - 0.6)) if z > 24 else 3.5 * max(0, math.cos(a - 0.6)))
            V.append((r * math.cos(a), r * math.sin(a), high))
    for i in range(n):  # the inside of its broken rim
        a = i * TAU / n
        V.append((6.2 * math.cos(a), 6.2 * math.sin(a), V[(len(rows) - 1) * n + i][2] - 0.3))
    for i in range(n):
        V.append((6.0 * math.cos(i * TAU / n), 6.0 * math.sin(i * TAU / n), 14))
    V.append((0, 0, 14))
    for k in range(len(rows) + 1):
        for i in range(n):
            a, b = k * n + i, k * n + (i + 1) % n
            T += [(a, b, b + n), (a, b + n, a + n)]
    T += [((len(rows) + 1) * n + i, (len(rows) + 1) * n + (i + 1) % n, len(V) - 1) for i in range(n)]
    m.add(lean(rough_(Mesh(V, T), 4, 0.45, 3)), "#958d78", top=STONE_TOP, low="#565243", moss=DAMP_TOP, mossy=0.7, sharp=30, patchy=0.4)
    for z in (12.5, 23.5):  # string courses
        r = float(np.interp(z, [q[0] for q in rows], [q[1] for q in rows]))
        m.add(lean(tube([(r * math.cos(a), r * math.sin(a), z - (2.6 * max(0, math.cos(a - 0.6)) if z > 20 else 0)) for a in np.linspace(0, TAU, n + 1)], 0.55, 4, False)), STONE_TOP, low=STONE_LOW, sharp=30)
    for a, z in ((0.35, 7.5), (1.75, 7.5), (1.2, 17.5), (2.6, 18), (-1.6, 7.5)):  # narrow windows, one frame of hewn stone each
        r = float(np.interp(z, [q[0] for q in rows], [q[1] for q in rows]))
        o = np.array((math.cos(a), math.sin(a), 0))
        m.add(lean(box(o * (r + 0.05) + (0, 0, z), (0.9, 2.3, 4.4), 0, (0, 0, math.degrees(a)))), STONE_TOP, low=STONE_LOW, sharp=25)
        m.add(lean(box(o * (r + 0.3) + (0, 0, z), (0.9, 1.3, 3.4), 0, (0, 0, math.degrees(a)))), "#2f2c26", patchy=0, sharp=25)
    for k, (x, y, w) in enumerate(((11, 6, 5), (13, -3, 4), (7, 11, 3.5))):  # fallen blocks
        m.add(box((x, y, 0.4), (w, w * 0.7, w * 0.6), 0.3, (k * 20, 14, k * 50)), "#958d78", top=STONE_TOP, low="#565243", moss=DAMP_TOP, mossy=0.7, sharp=30, seed=k)
    m.shaded = 0.4
    m.tris = 900
