"""The Windy Downs: the Breathing One, asleep on his side along the ridge, and what the small people built in his shelter:
thatched longhouses, post mills, dry stone walls, and the wheat that bends to his breath. The picture it comes from is
art/concept/downs.py. The sleeper looks to -Y (south in the game when he is placed unturned); everything else to +Y."""
# set: WorldDowns
import functools

from model import *
from model import _noise
from skimage.measure import marching_cubes

from nature import leaf, leaves, limb as bough, trunk

ROUGH = "BreathingBody BreathingHand DryStone WindStone ThreshFloor".split()  # rough stone in the game (Plaster)

RUNE = "#7fe6f2"
STONE, STONE_TOP, STONE_LOW = "#c2b294", "#ddcfae", "#94836a"
TURF, TURF_TOP, TURF_LOW = "#8fa047", "#b5b458", "#6f8238"
WHEAT, WHEAT_TOP, WHEAT_LOW = "#d9a441", "#f4d488", "#a07a34"
THATCH, THATCH_TOP, THATCH_LOW = "#c49a55", "#e2c283", "#86683a"
TIMBER, TIMBER_TOP, TIMBER_LOW = "#7d5a3c", "#a67e55", "#4c3524"
LIT = "#ffd98a"
POPLAR = ("#7d9a40", "#c6c45e", "#48662f")
THORN = ("#6d8238", "#b0b04e", "#3f5528")


# ---- soft bodies: distances that melt into each other


def ellipsoid(X, at, r):
    q = (X - at) / r
    k = np.linalg.norm(q, axis=-1)
    return k * (k - 1) / np.maximum(np.linalg.norm(q / r, axis=-1), 1e-6)


def limb(X, a, b, r0, r1):
    a, b = np.array(a, float), np.array(b, float)
    t = np.clip((X - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(X - a - t[..., None] * (b - a), axis=-1) - (r0 + (r1 - r0) * t)


def melt(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4


def dig(a, b, k):
    return -melt(-a, b, k)


def skin_of(field, low, high, step):
    axes = [np.arange(l, h + step, step) for l, h in zip(low, high)]
    X = np.stack(np.meshgrid(*axes, indexing="ij"), -1).astype(np.float32)
    V, T, _, _ = marching_cubes(field(X), 0, spacing=(step,) * 3)
    m = Mesh(V + np.array(low), T[:, ::-1])
    a, b, c = (m.V[m.T[:, i]] for i in range(3))
    if np.einsum("ij,ij->", a, np.cross(b, c)) < 0:
        m.T = m.T[:, ::-1]
    return m


# ---- the Breathing One, drawn in units of 0.86 studs. 0,0,0 is the ridge under his waist, his head to +X, his face to -Y

HEAD = np.array((108.0, -20.0, 50.0))
_c, _y = math.radians(46), math.radians(16)
UP = np.array((math.sin(_c), 0, math.cos(_c)))  # to his crown
OUT = np.array((-math.sin(_y), -math.cos(_y), 0.1))
OUT = OUT - UP * (OUT @ UP)
OUT /= np.linalg.norm(OUT)
SIDE = np.cross(OUT, UP)  # to the viewer's right, more or less
SIDE *= np.sign(SIDE[0])


def face(X):
    q = X - HEAD
    F = np.stack([q @ SIDE, q @ UP, q @ OUT], -1)
    M = F.copy()
    M[..., 0] = np.abs(M[..., 0])
    d = ellipsoid(F, (0, 5, -3), (27, 34, 28))
    d = melt(d, ellipsoid(F, (0, -18, 3), (20, 18, 20)), 10)
    d = melt(d, limb(M, (2, 12.0, 22.5), (20, 10.5, 15.5), 4.6, 3.8), 5)  # brow
    d = dig(d, ellipsoid(M, (11.5, 2.2, 28), (10.5, 6.2, 6.8)), 5)
    d = melt(d, ellipsoid(M, (11.8, 1.6, 17.0), (8.6, 5.6, 7.4)), 1.0)  # lids
    d = melt(d, limb(F, (0, 11, 24.5), (0, -7.0, 31.5), 2.8, 4.1), 3)  # nose
    d = melt(d, ellipsoid(M, (3.9, -7.6, 27.6), (3.0, 2.7, 4.0)), 2)
    d = melt(d, ellipsoid(M, (16, -7.5, 14.5), (8, 5.5, 7)), 10)  # cheekbone
    d = dig(d, ellipsoid(M, (15, -18, 21), (5, 8, 5)), 7)
    lips = np.minimum(limb(M, (0, -15.4, 26.2), (9.5, -17.8, 20.5), 2.5, 1.4), limb(M, (0, -22.6, 25.4), (8.5, -20.4, 20.2), 2.9, 1.5))
    d = melt(d, lips, 3)
    d = dig(d, ellipsoid(F, (0, -19.1, 27), (7.0, 2.0, 12)), 0.8)  # the breath comes out here
    d = melt(d, ellipsoid(F, (0, -31, 19), (9.5, 6.5, 8)), 6)  # chin
    return melt(d, ellipsoid(M, (27.5, 1, -3), (3.6, 9, 6)), 3)


WRIST, PALM = np.array((44.0, -78.0, 0.0)), np.array((60.0, -86.0, -5.0))


def trunk_of(X):
    d = ellipsoid(X, (36, 4, 42), (44, 34, 45))
    d = melt(d, ellipsoid(X, (-12, 2, 26), (50, 31, 37)), 14)
    d = melt(d, ellipsoid(X, (-62, 4, 40), (35, 36, 42)), 16)
    d = melt(d, limb(X, (50, 6, 58), (92, -2, 48), 27, 21), 12)
    d = melt(d, limb(X, (-64, -6, 54), (-122, -50, 34), 30, 20), 10)
    d = melt(d, limb(X, (-122, -50, 34), (-186, -8, 12), 20, 13), 6)
    d = melt(d, limb(X, (-66, 0, 16), (-128, -24, 8), 28, 20), 8)
    d = melt(d, limb(X, (-128, -24, 8), (-196, 14, 2), 19, 14), 8)
    d = melt(d, ellipsoid(X, (-197, -18, 14), (12, 22, 14)), 6)
    d = melt(d, limb(X, (70, -14, 6), (132, -34, 8), 19, 17), 8)  # the arm under his head
    d = melt(d, limb(X, (132, -34, 8), (150, -4, 30), 17, 13), 6)
    d = melt(d, ellipsoid(X, (46, -8, 78), (27, 24, 24)), 8)  # shoulder
    arm = melt(limb(X, (44, -14, 78), (4, -50, 46), 19, 15), limb(X, (4, -50, 44), WRIST, 16, 11), 5)
    d = melt(d, arm, 4)
    return d


def hand_of(X):
    """His upper hand, laid flat on the grass, the fingers a little spread, down the bank towards the village"""
    q = (X - WRIST) @ rotation(0, 0, -52)
    X = q @ rotation(0, 17, 0) + WRIST
    d = limb(X, WRIST - (9, -6, -9), WRIST, 11.5, 10.5)
    d = melt(d, ellipsoid(X, PALM + (0, 0, 1), (16, 15, 8)), 7)
    for i, (long, y, way) in enumerate(((19, -98.5, -0.32), (25, -91, -0.12), (24, -82.5, 0.04), (19, -74.5, 0.18))):
        a = np.array((68.0, y, -1.0))
        b, c = a + (long * 0.5, long * 0.5 * way, 1.0), a + (long, long * way, -5.0)
        d = melt(d, np.minimum(limb(X, a - (9, 0, 0), b, 4.6, 4.3), limb(X, b, c, 4.4, 3.4)), 1.0)
    return melt(d, melt(limb(X, (50, -72, 1), (62, -63, -1), 5.4, 4.6), limb(X, (62, -63, -1), (75, -60, -6), 4.6, 3.5), 1), 1.5)


LARGE = 0.86


def hewn(m, mesh, size, seed, grow, tris, crack, keep=None):
    """Broad fitted plates like the golem's, turf lying thick over whatever looks up"""
    skin, joint = stones(mesh, size, crack, crack * (0.12 if keep else 0.55), seed)
    N, low = mesh.normals(), _noise(mesh.V, 26, seed) + 0.5 * _noise(mesh.V, 9, seed + 1)
    turf = np.clip((N[:, 2] + 0.42 * low - grow) * 7, 0, 1)
    if keep is not None:
        turf *= keep(mesh.V)
        joint = joint * 0.7
    skin.V += np.where(turf > 0.5, 1.5, 0)[:, None] * N
    out = paint(skin, STONE, top=STONE_TOP, low=STONE_LOW, joint=joint, patchy=0.14, seed=seed, sharp=70)
    damp = np.clip((_noise(mesh.V, 18, seed + 3) - 0.12) * 4, 0, 1) * np.clip(N[:, 2] + 0.7, 0, 1) * 0.55
    out.C += (linear(MOSS_LOW) * 0.9 - out.C) * damp[:, None] * (0 if keep else 1)
    grass = linear(TURF) + (linear(TURF_TOP) - linear(TURF)) * np.clip(0.5 + low * 1.1, 0, 1)[:, None]
    grass = grass + (linear(TURF_LOW) - grass) * np.clip(1.15 - N[:, 2] * 1.3, 0, 1)[:, None]
    out.C += (grass - out.C) * turf[:, None]
    m.parts.append(lighter(out, tris))
    return out


def _patch(bm):
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    out = Mesh([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


def laid(m, parts, voxel, size, each=22, core=90, deep=0.16, gap=0.05, bulge=0.05, seed=0, mossy=0.62, colour=ROCK, top=ROCK_TOP, low=ROCK_LOW, joint=MOSS_LOW):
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
    under = skin.copy()
    under.V = skin.V - skin.normals() * deep * size * 0.8
    m.add(under, joint, tris=core, top=MOSS, sharp=80)
    whole = paint(merged(*patches), colour, top=top, low=low, moss=MOSS_TOP, joint=np.concatenate(sunk) ** 1.5 * 0.55, mossy=mossy, sharp=48, seed=seed)
    mean, at = len(whole.V) / len(patches), 0
    for patch in patches:
        n = len(patch.V)
        patch.C, patch.S = whole.C[at : at + n] * rng.uniform(0.94, 1.06), whole.S[at : at + n]
        at += n
        m.parts.append(lighter(patch, max(8, int(each * (n / mean) ** 0.6))))
    return skin


def turf_on(V, N, grow, seed=4):
    return N[:, 2] + 0.40 * _noise(V, 26, seed) + 0.22 * _noise(V, 9, seed + 1) > grow


def thinned(mesh, tris, spare):
    """As lighter, but where `spare` is 1 it takes away most, where it is 0 least"""
    me = bpy.data.meshes.new("t")
    me.from_pydata(mesh.V.tolist(), [], mesh.T.tolist())
    o = bpy.data.objects.new("t", me)
    bpy.context.collection.objects.link(o)
    group = o.vertex_groups.new(name="spare")
    for k, w in enumerate(np.round(spare, 2)):
        group.add([k], float(w), "REPLACE")
    mod = o.modifiers.new("d", "DECIMATE")
    mod.ratio, mod.vertex_group, mod.vertex_group_factor = tris / len(mesh.T), "spare", 0.45
    bpy.context.view_layer.update()
    ready = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(ready)
    bpy.data.objects.remove(o)
    out = _patch(bm)
    near, index = cKDTree(mesh.V).query(out.V, k=3)
    w = 1 / (near + 1e-4)
    out.C = (mesh.C[index] * w[..., None]).sum(1) / w.sum(1)[:, None]
    out.S = mesh.S[index[:, 0]]
    return out


def studs(m):
    """From his own units to studs"""
    m.parts = [p.moved(size=LARGE) for p in m.parts]
    m.lights = [p.moved(size=LARGE) for p in m.lights]


def carve(m, start, way, across, up, strokes, size, r):
    """Strokes of a sign that glow, laid on what stands in m"""
    tree = BVHTree.FromPolygons(np.concatenate([p.V for p in m.parts]).tolist(), np.concatenate([p.T + sum(len(o.V) for o in m.parts[:i]) for i, p in enumerate(m.parts)]).tolist())
    for stroke in strokes:
        points = []
        for a_, b_ in curve(stroke, max(4, 3 * (len(stroke) - 1))):
            hit = tree.ray_cast(Vector(start + across * a_ * size + up * b_ * size), Vector(way))[0]
            if hit:
                points.append(np.array(hit) - way * r * 0.1)
        if len(points) > 1:
            m.glow(tube(points, r, 4), RUNE)


# signs of their own, no letters of any people: the curl of a breath, lines of wind, and a turned moon
CURL = [[(0.16 * t * math.cos(t), 0.16 * t * math.sin(t)) for t in np.linspace(1.0, 10.2, 9)]]
LINES = [[(-1.0, y), (-0.35, y + 0.16), (0.35, y - 0.16), (1.0, y)] for y in (0.55, 0)] + [[(-0.45, -0.55), (0.45, -0.55)]]
MOON = [[(0.8 * math.cos(t), 0.8 * math.sin(t)) for t in np.linspace(0.9, 5.4, 5)]]


def BreathingBody(m):
    """His body, legs and both arms, 330 long and 88 to the shoulder; it goes 20 into the ground"""
    whole = skin_of(trunk_of, (-214, -112, -26), (172, 46, 108), 2.2)
    laid(m, [whole], 3.0, 29, each=10, core=170, deep=0.075, gap=0.03, bulge=0.035, seed=4, mossy=2, colour=STONE, top=STONE_TOP, low=STONE_LOW, joint="#6f7a3a")
    # turf has grown over whatever looks up; stones that lie wholly under it are left out
    N = whole.normals()
    on = turf_on(whole.V, N, 0.50)
    tree = cKDTree(whole.V)
    m.parts = m.parts[:1] + [p for p in m.parts[1:] if not on[tree.query(p.V)[1]].all() and p.V[:, 2].max() > -8]
    T = whole.T[on[whole.T].all(1)]
    used, inverse = np.unique(T, return_inverse=True)
    rim = np.zeros(len(whole.V), bool)
    rim[whole.T[~on[whole.T].all(1)]] = True
    V = whole.V + N * np.where(rim, -1.2, 2.2)[:, None]
    low = _noise(V, 30, 6) + 0.5 * _noise(V, 10, 7)
    C = linear(TURF) + (linear(TURF_TOP) - linear(TURF)) * np.clip(0.5 + low, 0, 1)[:, None]
    C += (linear(TURF_LOW) - C) * np.clip(1.2 - N[:, 2] * 1.35, 0, 1)[:, None]
    m.parts.append(lighter(Mesh(V[used], inverse.reshape(-1, 3), C[used], np.full(len(used), 80.0)), 760))
    look, x, z = np.array((0, 1.0, 0)), np.array((1.0, 0, 0)), np.array((0, 0, 1.0))
    carve(m, np.array((48, -140, 77.0)), look, x, z, CURL, 5.4, 0.8)
    along, over = np.array((0.75, 0, -0.66)), np.array((0.66, 0, 0.75))
    for at, form in (((17, -140, 34.0), MOON), ((27, -140, 25), LINES[1:])):
        carve(m, np.array(at), look, along, over, form, 4.2, 0.6)
    studs(m)
    m.tris, m.shaded, m.reach = 2700, 0.5, 26


def BreathingHand(m):
    """His upper hand, laid flat on the bank above the village"""
    hewn(m, skin_of(hand_of, (14, -140, -40), (104, -46, 30), 0.8), 10, 2, 0.93, 900, 0.13)
    studs(m)
    m.tris, m.shaded, m.reach = 900, 0.5, 12


def BreathingHead(m):
    """His head on his arm, the eyes closed, the mouth a little open: that is where the wind comes from"""
    head = skin_of(face, HEAD - 46, HEAD + 46, 0.7)
    crown_only = lambda V: np.clip(((V - HEAD) @ UP - 14 - 0.35 * np.maximum((V - HEAD) @ OUT, 0)) / 6, 0, 1)
    whole = hewn(m, head, 26, 9, 0.12, 60000, 0.022, crown_only)
    q = np.stack([(whole.V - HEAD) @ a for a in (SIDE, UP, OUT)], -1)
    # the skull and the jaw are laid in stones, moss between them; round his eyes, nose and mouth he is one stone
    laid_, joint = stones(head, 21, 0.085, 0.03, 12)
    x, y = np.abs(q[:, 0]), q[:, 1]
    still = np.clip((1.25 - np.hypot(x / 19, (y + 6) / 21)) * 5, 0, 1) * np.clip((q[:, 2] - 4) / 6, 0, 1)
    whole.V += (laid_.V - head.V) * (1 - still)[:, None]
    bare = (1 - still) * (1 - crown_only(whole.V))
    whole.C += (linear(TURF_LOW) * 0.8 - whole.C) * np.clip(joint * 1.5, 0, 0.9)[:, None] * bare[:, None]
    damp = np.clip((_noise(head.V, 11, 21) + 0.35 * _noise(head.V, 4, 5) - 0.12) * 5, 0, 0.8) * bare
    whole.C += (linear(TURF) * 0.85 - whole.C) * damp[:, None]
    socket = np.clip(1.4 - 1.4 * np.linalg.norm((np.stack([x, y, q[:, 2]], -1) - (11.5, 7, 21)) / (10, 4.5, 9), axis=1), 0, 1)
    whole.C *= (1 - 0.45 * socket)[:, None]
    whole.S[:] = 46
    inside = (ellipsoid(q, (0, -19.1, 27), (7.3, 2.15, 13)) < 0) & (q[:, 2] > 10)
    whole.C[inside] = linear("#2a2018")
    # Most of what it may weigh goes into the face, little into what nobody sees
    m.parts = [thinned(whole, 1470, 0.12 + 0.5 * np.clip(1 - (q[:, 2] - 2) / 14, 0, 1))]
    tree = BVHTree.FromPolygons(whole.V.tolist(), whole.T.tolist())
    for s in (-1, 1):  # the closed lids meet in one dark line
        line = []
        for t in np.linspace(-1, 1, 7):
            start = HEAD + SIDE * s * (11.8 + 8.0 * t) + UP * (1.2 - 3.6 * math.sqrt(1 - (t * 0.95) ** 2)) + OUT * 60
            line.append(np.array(tree.ray_cast(Vector(start), Vector(-OUT))[0]) + OUT * 0.2)
        m.add(tube(line, [0.3, 0.75, 0.95, 1.0, 0.95, 0.75, 0.3], 4), "#4a3b29", patchy=0, sharp=80)
    for way in (((-15, 14), (-17.5, 6), (-16, -2), (-18.5, -9)),):  # old joints
        line = [np.array(tree.ray_cast(Vector(HEAD + SIDE * a_ + UP * b_ + OUT * 60), Vector(-OUT))[0]) for a_, b_ in way]
        m.add(tube(line, [0.15] + [0.55] * (len(line) - 2) + [0.15], 3, False), "#5c5334", patchy=0, sharp=80)
    carve(m, HEAD + OUT * 60 + UP * 18.5 - SIDE * 1, -OUT, SIDE, UP, LINES, 4.2, 0.5)
    studs(m)
    m.tris, m.shaded, m.reach = 1620, 0.5, 26


# ---- the village


def wall_of(m, mesh, size, tris, seed=0, voxel=None, mossy=0.75):
    skin, joint = stones(fused([mesh], voxel or size * 0.16, 1), size, 0.14, 0.09, seed)
    m.add(skin, "#b7a98f", top="#d6cab0", low="#857860", joint=joint, moss=MOSS_LOW, mossy=mossy, sharp=45, tris=tris, seed=seed)


def wood(m, a, b, r, sides=4):
    m.add(tube([a, b], r, sides), TIMBER, top=TIMBER_TOP, low=TIMBER_LOW, sharp=35)


def hip_roof(long, wide, foot, ridge, inset):
    """A hipped prism: long along X"""
    l, w = long / 2, wide / 2
    V = [(-l, -w, foot), (l, -w, foot), (l, w, foot), (-l, w, foot), (-l + inset, 0, ridge), (l - inset, 0, ridge)]
    return Mesh(V, [(0, 2, 1), (0, 3, 2), (0, 1, 5), (0, 5, 4), (2, 3, 4), (2, 4, 5), (1, 2, 5), (3, 0, 4)])


def thatched(m, long, wide, foot, ridge, inset, seed, tris=420):
    skin = fused([hip_roof(long, wide, foot, ridge, inset), box((0, 0, foot + 0.1), (long - 0.6, wide - 0.6, 1.7), 0.3)], 0.42, 5)
    skin.V[:, 2] -= 0.5 * np.exp(-((skin.V[:, 0] / long * 4) ** 2)) * (skin.V[:, 2] > ridge * 0.6)
    skin = rough_(skin, 2.4, 0.28, seed)
    roof = paint(skin, THATCH, top=THATCH_TOP, low=THATCH_LOW, sharp=75, patchy=0.25, seed=seed)
    streak = np.sin(skin.V[:, 0] * 5.1 + 2 * np.sin(skin.V[:, 2] * 1.3)) * 0.07 + np.sin(skin.V[:, 0] * 1.7 + seed) * 0.06
    roof.C = np.clip(roof.C * (1 + streak)[:, None], 0, 1)
    roof.C[skin.V[:, 2] < foot - 0.2] *= 0.45
    m.parts.append(lighter(roof, tris))
    cap = fused([hip_roof(long - 2 * inset + 3.0, 3.4, ridge - 1.9, ridge + 0.75, 1.2)], 0.3, 2)  # the ridge is laid double
    m.add(rough_(cap, 1.2, 0.16, seed), "#a47c42", top="#c9a263", tris=90, sharp=70)


def longhouse(m, long, seed, extra=False):
    w = 8.6
    wall_of(m, box((0, 0, 1.4), (long, w, 6.0), 0.4), 1.7, 150, seed)
    thatched(m, long + 3.2, w + 3.6, 4.0, 11.6, 4.4, seed, 190)
    y = w / 2
    at = -long * 0.12
    m.add(box((at, y + 0.02, 1.8), (2.1, 0.5, 3.7), 0), "#5b3f2a", low="#3a281a")
    for x in (-1.25, 1.25):
        wood(m, (at + x, y + 0.2, -0.3), (at + x, y + 0.2, 4.2), 0.3)
    for x in (-long * 0.36, long * 0.14, long * 0.36):
        m.add(box((x, y + 0.05, 2.5), (1.9, 0.5, 1.9), 0), TIMBER_LOW)
        m.glow(box((x, y + 0.24, 2.5), (1.35, 0.3, 1.35), 0.0), LIT)
    for s in (-1, 1):
        m.add(box((s * (long / 2 + 0.04), 0.4, 2.6), (0.4, 1.7, 1.7), 0), TIMBER_LOW)
        m.glow(box((s * (long / 2 + 0.16), 0.4, 2.6), (0.3, 1.2, 1.2), 0), LIT)
    wall_of(m, box((long * 0.24, -1.2, 10.4), (2.2, 2.0, 5.6), 0.2), 1.1, 40, seed + 3)
    if extra:  # a wing for the animals
        wall_of(m, box((-long * 0.3, y + 3.6, 1.2), (6.4, 7.6, 5.0), 0.4), 1.7, 80, seed + 5)
        wing = Model("w")
        thatched(wing, 11, 9.4, 3.4, 8.8, 3.4, seed + 7, 120)
        m.parts += [p.moved((-long * 0.3, y + 2.6, 0), (0, 0, 90)) for p in wing.parts]
        m.add(box((-long * 0.3, y + 7.35, 1.6), (3.0, 0.4, 3.4), 0), "#5b3f2a", low="#3a281a")
    m.tris, m.shaded, m.reach = 760 if extra else 560, 0.5, 5


def LongHouse(m):
    """A house 20 long and 12 high, the door to the front, its chimney at the right"""
    longhouse(m, 20, 1)


def Farm(m):
    """The farm, 24 long, with a byre that comes to the front"""
    longhouse(m, 24, 2, True)


def Cottage(m):
    """14 long"""
    longhouse(m, 14, 3)
    m.tris = 500


def PostMill(m):
    """A mill that turns on one oak post, 23 to its ridge; the axle of its sails ends at (0, 6.2, 17.4)"""
    wall_of(m, merged(*[box((3.6 * a, 3.6 * b, 0.2), (2.4, 2.4, 3.0), 0.3) for a, b in ((1, 1), (-1, 1), (1, -1), (-1, -1))]), 1.3, 64, 1)
    m.add(drum((0, 0, -1), 0.95, 12, 0.8, 6), TIMBER, low=TIMBER_LOW)
    for a, b in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        wood(m, (3.8 * a, 3.8 * b, 1.6), (0.4 * a, 0.4 * b, 8.2), 0.42, 3)
    for a in (1, -1):
        wood(m, (4.6, 4.6 * a, 1.9), (-4.6, -4.6 * a, 1.9), 0.5)
    m.add(box((0, 0, 14.6), (7.0, 8.8, 10.4), 0), "#9a7f5e", top="#bda27c", low="#74593f", sharp=20)
    for i in range(6):  # weather boards
        m.add(box((0, 0, 10.4 + i * 1.7), (7.3 - i * 0.02, 9.1, 0.26), 0), "#7f6547", sharp=20)
    roof = Mesh([(-4.3, -5.3, 19.2), (4.3, -5.3, 19.2), (0, -5.3, 23.6), (-4.3, 5.5, 19.2), (4.3, 5.5, 19.2), (0, 5.5, 23.6)], [(0, 1, 2), (3, 5, 4), (0, 2, 5), (0, 5, 3), (1, 4, 5), (1, 5, 2), (0, 3, 4), (0, 4, 1)])
    m.add(rough_(fused([roof], 0.4, 2), 2, 0.15, 3), THATCH, top=THATCH_TOP, low=THATCH_LOW, tris=90, sharp=60)
    m.add(box((3.56, 1.5, 15.4), (0.25, 1.3, 1.6), 0), TIMBER_LOW)
    m.add(box((0, -4.5, 13), (2.0, 0.3, 3.8), 0), TIMBER_LOW)
    wood(m, (0, -4, 9.6), (0, -15, 0.2), 0.36)  # tail pole
    m.add(box((0, -8.0, 5.2), (1.9, 0.3, 12.4), 0, (33, 0, 0)), TIMBER, low=TIMBER_LOW)  # and the stair
    m.add(drum((0, 4, 17.4), 0.45, 2.6, sides=6, turn=(-90, 0, 0)), TIMBER_LOW)
    m.tris, m.shaded = 560, 0.45


def sails(m, cloth):
    for k in range(4):
        one = Model("s")
        one.add(box((0, 0, 6), (0.42, 0.42, 12.4), 0), TIMBER, sharp=30)
        one.add(box((2.1, 0.0, 7.4), (0.16, 0.16, 9.4), 0), TIMBER)
        for z in np.linspace(2.8, 12, 3 if cloth else 4):
            one.add(box((0.95, 0, z), (2.5, 0.14, 0.2), 0), TIMBER)
        if cloth:
            one.add(sheet([(0.15, 0.16, 2.9), (2.1, 0.3, 2.9), (2.1, 0.3, 11.2), (0.15, 0.16, 11.9)], [(0, 1, 2, 3)], 0.06), "#d9cba8", low="#b9a67e", patchy=0.2, seed=k)
        m.parts += [p.moved((0, 0, 0), (0, k * 90 + 22, 0)) for p in one.parts]
    m.tris, m.shaded = 400, 0.1


def MillSails(m):
    """Four common sails 12 long round an axle along Y, cloth set on them"""
    sails(m, True)


def MillArms(m):
    """The same without their cloth"""
    sails(m, False)


def Stook(m):
    """Six sheaves set up to dry, 3.4 tall"""
    rng = np.random.default_rng(5)
    for i in range(6):
        a = i * math.pi / 3
        foot, head = np.array((1.1 * math.cos(a), 1.5 * math.sin(a), 0)), np.array((0.25 * math.cos(a), 0.7 * math.sin(a), 2.5))
        m.add(tube([foot, foot * 0.55 + head * 0.45 + (0, 0, 0.1), head, head + (0.3 * math.cos(a), 0.3 * math.sin(a), 1.0)], [0.62, 0.36, 0.5, 0.12], 5), WHEAT, top=WHEAT_TOP, low=WHEAT_LOW, sharp=50, seed=i)
        for _ in range(3):
            d = rng.normal(0, 0.35, 3)
            m.add(tube([head, head + (d[0] + 0.3 * math.cos(a), d[1] + 0.3 * math.sin(a), 1.1 + d[2] * 0.4)], [0.16, 0.02], 3), WHEAT_TOP)
    m.tris = 230


def DryStone(m):
    """12 long along X, 3.4 tall and 1.5 more in the ground: flat stones laid without mortar, the top course on edge"""
    core = box((0, 0, 0.5), (12.2, 0.9, 4.2), 0)
    m.add(core, "#6b5f4c", low="#6b5f4c")
    rng = np.random.default_rng(4)
    for row in range(3):
        x = -6.3
        while x < 6.0:
            l = rng.uniform(1.7, 3.0)
            stone = rock((x + l / 2, rng.uniform(-0.08, 0.08), 0.3 + row * 0.95), (l * 1.12, 2.5 - row * 0.25, 1.12), int(rng.integers(999)), cuts=7, detail=1, rough=0.02)
            m.add(stone, "#b4a68c", top="#d5c9ad", moss=MOSS_LOW, mossy=0.98, sharp=40, patchy=0.25, seed=int(rng.integers(99)), tris=12)
            x += l
    for i in range(8):
        m.add(rock((-5.5 + i * 1.58, 0, 3.05), (1.3, 1.5, rng.uniform(0.9, 1.4)), i + 80, cuts=6, detail=1), "#bfb197", top="#dcd1b6", sharp=40, tris=12)
    m.tris, m.shaded, m.reach = 330, 0.5, 1.6


def Cart(m):
    """A two-wheeled cart, 9 long along Y with its shafts to the front, loaded with sheaves"""
    m.add(box((0, 0, 1.6), (3.0, 7.0, 0.3), 0), TIMBER, sharp=30)
    for s in (-1, 1):
        wood(m, (s * 1.0, 3, 1.6), (s * 0.8, 7.2, 0.3), 0.15)
        for y in (-3.2, 3.2):
            wood(m, (s * 1.45, y, 1.6), (s * 1.75, y, 3.3), 0.13, 3)
        wood(m, (s * 1.7, -3.4, 3.1), (s * 1.7, 3.4, 3.1), 0.12, 3)
        rim = [(s * 1.95, 1.35 * math.cos(a), 1.35 + 1.35 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 11)]
        m.add(tube(rim, 0.17, 4), TIMBER_LOW)
        for a in np.arange(3) * math.pi / 3:
            wood(m, (s * 1.95, 1.3 * math.cos(a), 1.35 + 1.3 * math.sin(a)), (s * 1.95, -1.3 * math.cos(a), 1.35 - 1.3 * math.sin(a)), 0.09, 3)
    m.add(rough_(fused([ball((0, -0.2, 3.2), (1.9, 3.6, 1.7), 3)], 0.3), 1.0, 0.75, 3), WHEAT, top=WHEAT_TOP, low=WHEAT_LOW, tris=90, patchy=0.25, sharp=60)
    m.tris = 420


def ThreshFloor(m):
    """A round floor of worn slabs, 40 across, its top at 0.3"""
    m.add(drum((0, 0, -4), 19.6, 4.15, 19.4, 16), "#94856a", low="#6b5f4c")
    rng = np.random.default_rng(2)
    for ring, count in ((0, 1), (6.6, 6), (13, 11), (18.2, 0)):
        for i in range(count):
            a = 2 * math.pi * (i + rng.uniform(-0.12, 0.12)) / count + ring
            wide = 6.6
            m.add(rock((ring * math.cos(a), ring * math.sin(a), -0.12), (wide * 1.08, wide * 1.04, 1.5), int(rng.integers(999)), cuts=8, detail=1, rough=0.02).moved(), "#c9bc9f", top="#dbd0b4", low="#a89a7e", moss=MOSS_LOW, mossy=0.99, sharp=30, patchy=0.2, seed=i, tris=14)
    m.tris, m.shaded, m.reach = 330, 0.4, 3


def WoolSack(m):
    """A sack of wool, 6 wide and 7 tall, tied at the top"""
    sack = lathe([(0, 0), (2.6, 0), (3.2, 1.2), (3.1, 3.2), (2.0, 4.6), (0.7, 5.2), (1.1, 5.9), (0, 5.8)], sides=8)
    m.add(rough_(sack, 2.2, 0.35, 2), "#cbb488", top="#e2d2ac", low="#94805a", sharp=80, patchy=0.2)
    m.add(lathe([(0.7, 5.0), (0.95, 5.1), (0.95, 5.4), (0.7, 5.5)], sides=5), TIMBER_LOW, patchy=0)
    m.add(rough_(ball((0.4, 0.2, 6.2), (1.1, 1.0, 0.7), 1), 0.5, 0.15, 1), "#e8dfca", low="#b9ac90", sharp=85, tris=30)
    m.tris = 125


def Heap(m):
    """Threshed grain, 4 across and 2 high"""
    m.add(rough_(lathe([(2.1, -0.3), (1.8, 0.3), (0.9, 1.3), (0.2, 1.9), (0, 1.95)], sides=9), 1.2, 0.18, 1), "#d3a550", top="#eccb80", low="#a07c3a", sharp=80, patchy=0.2)
    m.tris = 70


def SailCloth(m):
    """New sailcloth on its roller, 8 long along X, tied twice; its middle at 0"""
    m.add(tube([(-4.6, 0, 0), (4.6, 0, 0)], 0.22, 5), TIMBER, low=TIMBER_LOW)
    m.add(rough_(tube([(-3.8, 0, 0), (-1, 0, 0.03), (1.4, 0, -0.03), (3.8, 0, 0)], [0.8, 0.86, 0.84, 0.8], 8), 1, 0.06), "#d9cba8", top="#ece0c2", low="#a8966e", patchy=0.2)
    for x in (-2.1, 2.1):
        m.add(tube([(x - 0.15, 0, 0), (x + 0.15, 0, 0)], 0.93, 8), TIMBER_LOW)
    m.tris = 110


# ---- old things


def WindStone(m):
    """One of the listening stones: 21 tall, leaning to +X, with the hole the wind goes through and a sign under it"""
    def field(X):
        x = X[..., 0] - 1.8 * (X[..., 2] / 21) ** 2
        z = X[..., 2]
        half = 4.6 - 0.05 * z + 0.5 * np.sin(z * 0.4)
        d = np.maximum(np.abs(x) - half, np.abs(X[..., 1]) - (2.3 - 0.03 * z))
        d = np.maximum(d, (0.12 * x + z - 21.5))
        d = np.maximum(d, (np.abs(x) * 0.8 + z - 23))
        return dig(d, np.hypot(x - 0.2, z - 15.2) - 2.1, 0.8)

    skin, joint = stones(rough_(skin_of(field, (-8, -5, -5), (9, 5, 24), 0.45), 3, 0.35, 2), 9, 0.03, 0.03, 4)
    m.add(skin, STONE, top=STONE_TOP, low=STONE_LOW, joint=joint, moss=MOSS_TOP, mossy=0.75, sharp=50, seed=5, tris=250)
    for s in (-1, 1):
        carve(m, np.array((0.5, s * 20, 8.6)), np.array((0, -s * 1.0, 0)), np.array((-s * 1.0, 0, 0)), np.array((0, 0, 1.0)), LINES[1:], 2.6, 0.32)
    m.tris, m.shaded, m.reach = 250, 0.5, 6


def ThreadThorn(m):
    """A very old thorn, 34 tall, that the breath has bent over to +X; threads of wool are tied to its twigs"""
    trunk(m, [(0, 0, -1), (-1.4, 0.4, 5), (0.6, 0, 11), (4.6, 0.3, 17), (10, 0, 21)], 2.2, tris=110, roots=5, spread=1.4, colour="#7a6650", low="#4a3d2e")
    bough(m, [(0.4, 0, 10), (-1.0, 3, 15), (3.0, 5.4, 21)], 1.0, 0.35, "#7a6650")
    bough(m, [(2.4, 0, 14), (5, -4.4, 18), (11, -6, 21)], 0.9, 0.3, "#7a6650")
    tufts = [((11, 0, 24), (8.6, 6.4, 5.0), 62), ((4.0, 5.2, 24.5), (6.0, 4.8, 4.2), 38), ((12, -6.4, 21.5), (6.4, 4.4, 3.8), 36), ((19, 1.0, 20.6), (5.0, 4.0, 3.2), 26)]
    for i, (at, r, count) in enumerate(tufts):
        for part in leaves(at, r, 20 + i, THORN, count, 40):
            m.add(part)
    rng = np.random.default_rng(6)
    for i in range(22):  # threads, undyed, madder and woad
        at, r, _ = tufts[i % 4]
        a = rng.uniform(0, 6.28)
        p = np.array(at) + (r[0] * 0.8 * math.cos(a), r[1] * 0.8 * math.sin(a), -r[2] * 0.45)
        long = rng.uniform(3.0, 5.4)
        way = np.array((long * 0.45, 0, -long * 0.85))
        d = np.array((0.0, 0.17, 0))
        V = [p - d, p + d, p + way * 0.55 + d + (0.3, 0, 0), p + way * 0.55 - d + (0.3, 0, 0), p + way + (0.9, 0, 0.3)]
        colour = linear(("#efe4cc", "#b4523c", "#efe4cc", "#54789a")[i % 4])
        T = [(0, 1, 2), (0, 2, 3), (3, 2, 4), (0, 2, 1), (0, 3, 2), (3, 4, 2)]
        m.parts.append(Mesh(V, T, np.tile(colour, (5, 1)), np.full(5, 80.0)))
    m.tris, m.shaded, m.reach = 900, 0.35, 10


# ---- what grows


def Poplar(m):
    """34 tall, slim, its leaves in upright plumes, pushed over a little towards +Y by the wind"""
    trunk(m, [(0, 0, -1), (0, 0.3, 8), (0, 1.4, 19), (0, 3.6, 31)], 0.95, tris=30, roots=3)
    for i, (at, r, count) in enumerate((((0, 0.2, 9.5), (2.7, 2.8, 5.4), 32), ((0.3, 0.8, 16), (2.9, 3.0, 6.6), 40), ((-0.2, 2.0, 23), (2.5, 2.6, 6.6), 34), ((0, 3.4, 30), (1.5, 1.6, 5.4), 22))):
        for part in leaves(at, r, 40 + i, POPLAR, count, 30):
            m.add(part)
    m.tris, m.shaded = 540, 0.35


def grain_field(m):
    """24 by 12 of ripe wheat combed by the wind: long waves, and on them hundreds of ears that all lean over to +Y"""
    rng = np.random.default_rng(3)
    high = lambda x, y: 2.5 + 0.55 * math.sin(y * 1.05 + 0.5 * math.sin(x * 0.45)) + 0.25 * math.sin(x * 0.55 - y * 0.3)
    xs = np.array([-12.3, -12, -9, -6, -3, 0, 3, 6, 9, 12, 12.3])
    ys = np.array([-6.4, -6.0, -4.5, -3, -1.5, 0, 1.5, 3, 4.5, 6.0, 6.4])
    V, T, w = [], [], len(xs)
    for j, y in enumerate(ys):
        for i, x in enumerate(xs):
            edge = i in (0, w - 1) or j in (0, len(ys) - 1)
            rim = i in (1, w - 2) or j in (1, len(ys) - 2)
            V.append((x, y, -1.8 if edge else high(x, y) - (0.9 if rim else 0.25)))
    for j in range(len(ys) - 1):
        for i in range(w - 1):
            a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
            T += [(a, b, c), (a, c, d)] if (i + j) % 2 else [(a, b, d), (b, c, d)]
    body = paint(Mesh(V, T), "#eebb45", sharp=85, patchy=0.1)
    z = body.V[:, 2]
    crest = np.clip((np.sin(body.V[:, 1] * 1.05 + 0.5 * np.sin(body.V[:, 0] * 0.45)) + 1) / 2, 0, 1)
    body.C = np.where((z < 0)[:, None], linear("#b89a3c"), linear("#e0a030") * (1 - crest[:, None]) + linear("#ffd860") * crest[:, None])
    m.add(body)
    V, T, C = [], [], []
    root, tip = linear("#efb23c"), linear("#fff2ae")
    rows, cols = 8, 12
    for j in range(rows):
        for i in range(cols):
            x = -11.6 + 23.2 * (i + 0.5 * (j % 2) + rng.uniform(0, 0.5)) / cols
            y = -5.9 + 11.6 * (j + rng.uniform(0.1, 0.9)) / rows
            h, r, a = rng.uniform(1.0, 1.6), rng.uniform(0.4, 0.58), rng.uniform(-0.5, 0.5)
            z = high(x, y) - 0.35
            k = len(V)
            # An ear is a fat blade across the wind, bowed over at its tip
            V += [(x - r * math.cos(a), y - r * math.sin(a), z), (x + r * math.cos(a), y + r * math.sin(a), z), (x, y + 0.5, z + 0.1), (x + rng.uniform(-0.2, 0.2), y + h * 1.05, z + 0.35 + h * 0.72)]
            T += [(k, k + 1, k + 3), (k + 1, k + 2, k + 3), (k + 2, k, k + 3)]
            C += [root, root, root, tip * rng.uniform(0.86, 1)]
    # Stalks that lean out at the rim, so that a field has no walls
    rim = [(x, s * 5.9, 0, s) for s in (-1, 1) for x in np.linspace(-11.4, 11.4, 18)] + [(s * 11.9, y, s, 0) for s in (-1, 1) for y in np.linspace(-5.2, 5.2, 7)]
    for x, y, ox, oy in rim:
        k, h, r, slip = len(V), rng.uniform(2.6, 3.7), rng.uniform(0.45, 0.7), rng.uniform(-0.5, 0.5)
        V += [(x - r * oy + ox * 0.5, y + r * ox + oy * 0.5, -0.8), (x + r * oy + ox * 0.5, y - r * ox + oy * 0.5, -0.8), (x + ox * 1.0 + slip * oy, y + oy * 1.0 + slip * ox, h)]
        T += [(k, k + 1, k + 2)]
        C += [linear("#c4a03c"), linear("#c4a03c"), tip]
    m.add(Mesh(V, T, np.array(C), np.full(len(V), 20.0)))
    m.tris = 545
    m.shaded = 0.12


GrainField = functools.partial(grain_field)  # home.py makes the wheat of both areas from it: WorldHome/WheatField
