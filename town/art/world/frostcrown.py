# set: WorldFrostcrown
"""The Frostcrown (THEME.md): the Snowed-in One asleep on his folded arm, the stone and timber houses under his hand, the gem mine
at his wrist, firs, and what the giants left on the mountain."""
from model import *
from model import _noise

ROUGH = "SleeperHead SleeperArm SleeperHand SleeperShoulder Adit Boulder Spoil Bowl Seat IceGate CairnFoot CairnMiddle CairnTop WayCairn".split()  # rough stone in the game (Plaster), the rest is smooth

SNOW, SNOW_LOW = "#f3f7fc", "#cfdeef"
SLATE, SLATE_LOW = "#59636f", "#3d4651"
WALL, WALL_TOP, WALL_LOW = "#a39884", "#beb39c", "#6f6758"
TIMBER, TIMBER_LOW = "#6b4a33", "#432e20"
ICE, ICE_TOP, ICE_LOW = "#5fb2d6", "#d3eef8", "#1f6ea3"
FIR, FIR_LOW = "#2f5847", "#1c3a34"
WARM = "#ffbe6a"
JOINT = "#6a5f52"
MOSS = MOSS_TOP = SNOW  # what lies on his stones is snow
MOSS_LOW = SNOW_LOW


# ---- stone


def fitted(m, parts, voxel, size, each=22, core=90, deep=0.16, gap=0.05, bulge=0.05, seed=0, mossy=0.62, colour=ROCK, top=ROCK_TOP, low=ROCK_LOW, joint=MOSS_LOW):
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


def snowcap(m, skin, seed=0, thick=5.0, steep=0.55, tris=300, low=None):
    """Snow where the skin looks up: a thick soft layer with a rounded rim that follows the shape under it"""
    N, z = skin.normals(), skin.V[:, 2]
    blotch = np.array([bnoise.noise(Vector(p) / 22 + Vector((seed, 3.1, 0.4))) for p in skin.V])
    lies = np.clip((N[:, 2] - steep + 0.22 * blotch) * 4, 0, 1)
    if low is not None:
        lies *= z > low
    out = skin.copy()
    out.V = skin.V + (N * 0.45 + (0, 0, 0.6)) * (np.sqrt(lies) * thick)[:, None] - N * ((lies <= 0) * 2.0)[:, None]
    keep = lies[out.T].max(1) > 0
    used, back = np.unique(out.T[keep], return_inverse=True)
    m.add(Mesh(out.V[used], back.reshape(-1, 3)), SNOW, tris=tris, low=SNOW_LOW, sharp=88, patchy=0.03)


def skinned(parts, voxel=3.6):
    return fused(parts, voxel, 2)


def groove(m, skin, strokes, r=1.0):
    """The dark bed of a rune cut into the front of the skin; the rune itself is a model of its own, so that it can wake"""
    for line in strokes:
        m.add(tube(laid(skin, line) + (0, 0.5, 0), r * 2.0, 4), JOINT, patchy=0, sharp=80)


def laid(skin, line):
    Q = [(a, b) for p, q in zip(line, line[1:]) for a, b in zip(np.linspace(p[0], q[0], 4)[:-1], np.linspace(p[1], q[1], 4)[:-1])] + [line[-1]]
    return np.array([(x, reach(skin, x, z, 1, 2.5), z) for x, z in Q])


def rune(m, skin, strokes, r=1.0):
    """White, to be tinted: dark while his land sleeps"""
    for line in strokes:
        m.add(tube(laid(skin, line) + (0, 0.9 + r, 0), r * 0.9, 4), "#ffffff", patchy=0, sharp=80)
    m.shaded = 0


def icicle(at, r, long, sides=4):
    return lathe([(0, -long), (r, 0), (0, r * 0.6)], at, sides)


def ice(m, mesh, tris=None, sharp=30):
    m.add(mesh, ICE, top=ICE_TOP, low=ICE_LOW, sharp=sharp, patchy=0.12, tris=tris)


def drift(m, at, r, seed=0, tris=40):
    m.add(rough_(ball(at, r, 2), max(r) * 0.5, max(r) * 0.08, seed), SNOW, tris=tris, low=SNOW_LOW, sharp=88, patchy=0.03)


# ---- the sleeper, 1 unit = 1 stud at scale 1; Regions/Frostcrown lays him down. 0,0,0 is the ground before his chest,
# the front is +Y; SleeperHead has its own middle.

BROW = [[(0, 36), (0, 49)], [(-6.5, 46), (0, 39), (6.5, 46)]]
FORE = [((108, 20, 23), (58, 50, 50), 5), ((66, 36, 24), (62, 44, 46), 6), ((18, 46, 24), (62, 42, 44), 7), ((-28, 53, 25), (56, 40, 41), 8), ((-62, 58, 28), (34, 36, 35), 9)]
ARM_RUNES = [[[(x + a, 21 + b) for a, b in line] for line in sign] for x, sign in ((-18, [[(0, -8), (0, 8)], [(-6, 2), (0, 8), (6, 2)]]), (26, [[(0, -8), (6, 0), (0, 8), (-6, 0), (0, -8)]]))]
KNUCKLE = [((-104, 64, 41), (66, 62, 25), 1, 20), ((-80, 60, 34), (34, 38, 31), 2, 16)]


def face_():
    face = [
        rock((0, 24, -4), (68, 34, 60), 3, cuts=18), rock((0, 26, -32), (50, 32, 34), 4),
        box((0, 42, 22), (72, 19, 13), 4, (-10, 0, 0)), box((-20, 43, 25), (36, 19, 12), 4, (-8, 9, 7)), box((20, 43, 25), (36, 19, 12), 4, (-8, -9, -7)),
        box((0, 43, 4), (12, 22, 40), 4, (14, 0, 0)), box((0, 50, -12), (19, 14, 11), 4, (10, 0, 0)),
        box((24, 33, -11), (20, 20, 15), 5, (0, 24, -24)), box((-24, 33, -11), (20, 20, 15), 5, (0, -24, 24)),
        box((0, 38, -27), (35, 14, 7), 3), box((0, 37, -37), (28, 14, 8), 3),
    ]
    return rough_(fused(face, 1.5, 2), 13, 1.5, 4)


def SleeperHead(m):
    """112 tall, 0,0,0 is its middle: a long old face under one heavy brow, and a beard that froze"""
    skull = [rock((0, -8, 16), (86, 86, 78), 1, cuts=20), rock((0, -4, 40), (78, 74, 30), 2), rock((0, 0, -24), (66, 62, 52), 6, cuts=18)]
    fitted(m, skull, 3.0, 28, each=17, core=100, seed=3, joint=JOINT, mossy=0.7)
    face, joint = stones(face_(), 21, 0.05, 0.02, 6)
    m.add(face, ROCK, tris=620, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.86, joint=joint * 0.8, sharp=44)
    for s in (-1, 1):
        m.add(ball((s * 18, 34.5, 7), (11.5, 7.6, 7.5), 2), ROCK, tris=56, top=ROCK_TOP, low=ROCK_LOW, sharp=88, patchy=0.05)
        a = np.radians(np.linspace(200, 340, 6))  # the closed lid
        lash = np.stack([s * 18 + 12 * np.cos(a), 35.6 + 7.0 * np.sqrt(np.maximum(1 - np.cos(a) ** 2 * 0.9, 0)), 5.5 + 4.5 * np.sin(a)], -1)
        m.add(tube(lash, [0.5, 1.2, 1.5, 1.5, 1.2, 0.5], 4), "#3a3029", patchy=0, sharp=88)
        lump(m, (s * 44, -6, 0), (11, 24, 36), 11 + s, 40, mossy=0.8)  # ear
        drift(m, (s * 21, 42, 31.5), (17, 9, 3.6), 4 + s, 44)  # snow on the brow
    mouth = [(x, reach(face, x, -32 - abs(x) * 0.12, 1, 1.6) - 0.2, -32 - abs(x) * 0.12) for x in (-16, -9, 0, 9, 16)]
    m.add(tube(curve(mouth, 6), [0.5, 1.2, 1.4, 1.4, 1.2, 0.5], 4), "#3a3029", patchy=0, sharp=88)
    snowcap(m, fused([rock((0, -8, 17), (87, 87, 78), 1, cuts=20), rock((0, -4, 40), (79, 75, 30), 2)], 3.0, 2), 2, 7, 0.5, 170)
    rng = np.random.default_rng(5)
    for i in range(17):  # hoarfrost and ice in long locks that lie over his arm
        a = math.radians(-78 + i * 156 / 16)
        x, y = 33 * math.sin(a), 14 + 27 * math.cos(a)
        long = (32 + 24 * math.cos(a) ** 2) * rng.uniform(0.85, 1.12)
        root = -38 + 24 * abs(math.sin(a)) ** 2
        P_ = [(x * 0.9, y - 4, root), (x * 1.08, y + 5, root - long * 0.4), (x * 0.92, y + 3, root - long * 0.8), (x * 0.86, y + 1, root - long)]
        m.add(tube(P_, np.array((5.4, 7.2, 4.6, 0.4)) * rng.uniform(0.9, 1.15), 5, False), ("#dfeaf4", "#c3dcec", "#eef4fa")[i % 3], low="#8fbfdc", sharp=60)
    for x in (-37, -33, -28.5, -23, 24, 29, 33, 37.5):
        ice(m, icicle((x + rng.uniform(-1, 1), 48 - abs(x) * 0.1, 18), 1.7, rng.uniform(7, 15)))
    groove(m, fused([face_(), rock((0, -4, 38), (82, 82, 32), 2)], 2.5, 1), BROW, 0.75)
    m.tris = 1880


def RuneBrow(m):
    """On his forehead; stands where SleeperHead stands"""
    rune(m, fused([face_(), rock((0, -4, 38), (82, 82, 32), 2)], 2.5, 1), BROW, 0.8)


def fore():
    return [rock(at, size, seed) for at, size, seed in FORE]


def SleeperArm(m):
    """The forearm he sleeps on, along X; its elbow end goes into the hill"""
    fitted(m, fore(), 3.0, 24, each=17, core=130, seed=7, joint=JOINT, mossy=0.75)
    skin = skinned(fore(), 3.0)
    snowcap(m, skin, 9, 6, 0.62, 150)
    for sign in ARM_RUNES:
        groove(m, skin, sign, 0.7)
    m.tris = 1000


def RuneArm(m):
    skin = skinned(fore(), 3.0)
    for sign in ARM_RUNES:
        rune(m, skin, sign, 0.75)


def SleeperHand(m):
    """His hand stands on its fingertips and roofs a hollow 26 high; the wrist is where the forearm ends"""
    palm = [rock(at, size, seed, cuts=cuts) for at, size, seed, cuts in KNUCKLE]
    fitted(m, palm, 2.4, 22, each=16, core=60, seed=8, joint=JOINT, mossy=0.75)
    snowcap(m, fused(palm, 2.4, 2), 3, 5, 0.6, 80)
    for i, (x, y, way, long) in enumerate(((-122, 88, 58, 0.95), (-131, 74, 32, 1.1), (-133, 57, 8, 1.12), (-128, 40, -16, 0.95))):
        c, s = -math.cos(math.radians(way)), math.sin(math.radians(way))
        for k, (out, z, size, tilt) in enumerate(((6, 42, (30, 18, 18), 6), (28, 33, (28, 16.5, 16.5), 42), (43, 12, (34, 15, 15), 74))):
            stone_ = rock((0, 0, 0), size, i * 3 + k + 30, cuts=14, detail=3, rough=0.03).moved(turn=(0, tilt, 0)).moved((x + c * out * long, y + s * out * long, z), (0, 0, 180 - way))
            m.add(stone_, ROCK, tris=38, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.8, sharp=48, seed=i + k)
        drift(m, (x + c * 5, y + s * 5, 50.5), (11, 9, 3.4), i, 24)
    for k, (at, size, way) in enumerate((((-82, 88, 30), (21, 32, 20), (-28, 0, 8)), ((-85, 107, 12), (18, 21, 32), (12, 0, 8)))):
        lump(m, at, size, 50 + k, 46, way, mossy=0.85)  # the thumb
    m.tris = 850


def SleeperShoulder(m):
    """A shoulder that stands out of the ridge, 95 wide; 0,0,0 is its middle"""
    parts = [rock((0, 0, 0), (92, 84, 80), 1, cuts=20), rock((-34, -10, 6), (70, 70, 62), 2)]
    fitted(m, parts, 3.6, 34, each=11, core=50, seed=4, joint=JOINT, mossy=0.62)
    snowcap(m, fused(parts, 3.6, 2), 6, 9, 0.42, 80)
    m.tris = 300


def Icefall(m):
    """Water that froze on its way down, 40 wide, 60 high, against what lies behind it (-Y)"""
    rng = np.random.default_rng(2)
    for i in range(7):
        x = -17 + i * 5.6
        long = 60 * (1 - 0.35 * abs(i - 3) / 3) * rng.uniform(0.85, 1.1)
        P_ = [(x * 0.8, -6, 60), (x * 0.9, 2 + rng.uniform(-1, 2), 57), (x, 4 + rng.uniform(-1, 3), 60 - long * 0.5), (x * 1.05, 5 + rng.uniform(-1, 3), 60 - long)]
        ice(m, tube(P_, np.array((3.4, 4.6, 4.0, 1.0)) * rng.uniform(0.85, 1.2), 5, False), sharp=40)
    ice(m, rock((0, 1, 2), (42, 20, 14), 5, detail=2), tris=60, sharp=26)
    ice(m, rock((-3, -4, 56), (36, 16, 12), 6, detail=2), tris=40, sharp=26)
    drift(m, (0, -2, 62), (20, 9, 4), 2, 40)
    m.tris = 250


# ---- the village: stone below, timber above, a steep roof under snow


def slab(half, foot, ridge, long, thick, across=1, along=1, seed=None):
    """Both sides of a steep roof as one closed skin along Y; with a seed it is snow: uneven, thicker towards the eaves"""
    n_ = 2 * across
    u, v = np.linspace(-1, 1, n_ + 1), np.linspace(-long / 2, long / 2, along + 1)
    low = np.array([[(a * half, b, ridge - (ridge - foot) * abs(a)) for a in u] for b in v])
    n = np.array([(math.copysign(ridge - foot, a) if abs(a) > 0.01 else 0, 0, half) for a in u])
    n = n / np.linalg.norm(n, axis=1)[:, None]
    t = np.full((along + 1, n_ + 1), thick, float)
    if seed is not None:
        rng = np.random.default_rng(seed)
        t *= 0.8 + 0.35 * np.abs(u) + rng.uniform(-0.2, 0.2, t.shape)
        low[:, 0, 0] -= rng.uniform(0, 0.6, along + 1)
        low[:, -1, 0] += rng.uniform(0, 0.6, along + 1)
    top = low + n[None] * t[..., None]
    w = n_ + 1
    V, k, T = np.r_[top.reshape(-1, 3), low.reshape(-1, 3)], (along + 1) * w, []
    for j in range(along):
        for i in range(n_):
            a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
            T += [(a, b, c), (a, c, d)]
            if seed is None:
                T += [(a + k, c + k, b + k), (a + k, d + k, c + k)]
        for i, flip in ((0, 1), (n_, 0)):
            a, d = j * w + i, (j + 1) * w + i
            T += [(a, d, d + k), (a, d + k, a + k)] if flip else [(a, d + k, d), (a, a + k, d + k)]
    for j, flip in ((0, 0), (along, 1)):
        for i in range(n_):
            a, b = j * w + i, j * w + i + 1
            T += [(a, a + k, b + k), (a, b + k, b)] if not flip else [(a, b + k, a + k), (a, b, b + k)]
    return Mesh(V, T)


def plank(a, b, wide=0.5, deep=0.35):
    """A beam between two points that lies on a wall which looks along Y"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    return box((a + b) / 2, (wide, deep, np.linalg.norm(d)), 0, (0, math.degrees(math.atan2(d[0], d[2])), 0))


def window(m, at, turn=0, wide=1.4, high=1.6):
    put = lambda s: s.moved(turn=(0, 0, turn)).moved(at)
    m.add(put(box((0, 0, 0), (wide + 0.6, 0.3, high + 0.6), 0)), TIMBER_LOW, patchy=0)
    m.glow(put(box((0, 0.13, 0), (wide, 0.14, high), 0)), WARM)
    m.add(put(box((0, 0.22, 0), (0.16, 0.12, high), 0)), TIMBER_LOW, patchy=0)


def masonry(m, w, l, h, seed, each=2.6):
    """Walls of field stones: a rough core, and stones that stand out of it"""
    rng = np.random.default_rng(seed)
    m.add(box((0, 0, h / 2 - 0.6), (w, l, h + 1.2), 0), WALL_LOW, patchy=0)
    rows = max(2, round(h / 1.6))
    for side in range(4):
        far, long = (l, w) if side % 2 == 0 else (w, l)
        for r in range(rows):
            x = -long / 2 + (0 if r % 2 else -0.1)
            while x < long / 2 - 0.4:
                wide = min(rng.uniform(0.75, 1.3) * each, long / 2 - x + 0.1)
                tall = h / rows
                b = Mesh([(sx * (wide / 2 - 0.09), y, sz * (tall / 2 - 0.09)) for y, sx, sz in ((0, -1, -1), (0, 1, -1), (0, 1, 1), (0, -1, 1))], [(0, 2, 1), (0, 3, 2)])
                b.V[:, (0, 2)] *= 1 + rng.uniform(-0.09, 0.04, (4, 2))
                b.V[:, 1] = far / 2 + rng.uniform(0.1, 0.3, 4)
                b = b.moved((x + wide / 2, 0, (r + 0.5) * tall)).moved(turn=(0, 0, side * 90))
                m.add(b, (WALL, WALL_TOP, "#8f8676", "#a89a80")[int(rng.integers(4))], patchy=0.1, sharp=30)
                x += wide


def house(m, w, l, wall, ridge, seed, upper=0.0):
    """w wide, l deep, its gable and door to the front; `upper` is a timbered storey over the stones"""
    masonry(m, w, l, wall, seed, 3.7 if upper else 3.5)
    eave = wall + upper
    if upper:
        m.add(box((0, 0, wall + upper / 2), (w + 0.7, l + 0.7, upper), 0), "#d9cfb9", low="#b5a88e", sharp=30)
    gable = Mesh([(x, y, z) for y in (l / 2 + 0.3, -l / 2 - 0.3) for x, z in ((-w / 2 - 0.3, eave), (w / 2 + 0.3, eave), (0, ridge))], [(0, 2, 1), (3, 4, 5)])
    m.add(gable, "#8a6547" if not upper else "#d9cfb9", low=TIMBER_LOW if not upper else "#b5a88e", sharp=20)
    steep = (ridge - eave) / (w / 2)
    for s in (-1, 1):
        y = s * (l / 2 + 0.4)
        wood = lambda a, b, t=0.55: m.add(plank(a, b, t), TIMBER, low=TIMBER_LOW, sharp=30)
        wood((-w / 2 - 0.4, y, eave), (w / 2 + 0.4, y, eave))
        wood((-w * 0.27, y, eave + (ridge - eave) * 0.46), (w * 0.27, y, eave + (ridge - eave) * 0.46))
        if s > 0:
            wood((0, y, eave), (0, y, ridge - 0.4))
        if upper:
            for x in (-w / 2, -w / 6, w / 6, w / 2):
                wood((x, y, wall), (x, y, eave))
        for x in (-1, 1):  # the barge boards
            wood((x * (w / 2 + 1.5), s * (l / 2 + 1.35), eave - 1.5 * steep), (0, s * (l / 2 + 1.35), ridge + 0.1), 0.65)
    half = w / 2 + 1.7
    m.add(slab(half, ridge - steep * half, ridge, l + 3, 0.5), SLATE, low=SLATE_LOW, sharp=25, patchy=0.2)
    m.add(slab(half * 0.93, ridge + 0.45 - steep * half * 0.93, ridge + 0.45, l + 2.6, 1.15, 2, 3, seed), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03)
    cx, cy = -w * 0.22, -l * 0.2
    m.add(box((cx, cy, (eave + ridge + 2.6) / 2), (2.0, 2.0, ridge + 2.6 - eave), 0.12), WALL, top=WALL_TOP, low=WALL_LOW, sharp=30)
    m.add(box((cx, cy, ridge + 2.5), (2.4, 2.4, 0.6), 0), SNOW, patchy=0, sharp=30)
    x = w * 0.17
    m.add(box((x, l / 2 + 0.25, 1.65), (2.5, 0.5, 3.7), 0), TIMBER_LOW, patchy=0)
    m.add(box((x, l / 2 + 0.45, 1.5), (1.8, 0.4, 3.0), 0), "#80583a", low=TIMBER_LOW, sharp=30)
    m.add(box((x, l / 2 + 1.0, 0.1), (3, 1.6, 0.6), 0), WALL_TOP, sharp=30)
    window(m, (-w * 0.25, l / 2 + 0.3, wall * 0.62), 0, 1.4, 1.4)
    if upper:
        for x in (-w / 3, w / 3):
            window(m, (x, l / 2 + 0.4, wall + upper * 0.52))
    window(m, (0, l / 2 + 0.4, eave + (ridge - eave) * 0.25))
    for s in (-1, 1):
        for y in ((-l * 0.25, l * 0.22) if l > 12 else (0,)):
            window(m, (s * (w / 2 + (0.4 if upper else 0.25)), y, (wall + upper * 0.5) if upper else wall * 0.62), -s * 90)
    drift(m, (-w / 2, l * 0.1, -0.4), (2.0, l * 0.4, 1.5), seed, 26)
    drift(m, (0, -l / 2, -0.3), (w * 0.5, 2.3, 1.7), seed + 1, 26)
    m.shaded = 0.35
    m.tris = 900


def HouseSmall(m):
    """12.9 to the top of its chimney"""
    house(m, 8.4, 9.5, 3.6, 10.4, 1)
    m.tris = 520


def HouseLong(m):
    house(m, 9.4, 14, 3.9, 11.6, 2)
    m.tris = 600


def HouseTall(m):
    house(m, 9.0, 10.5, 3.7, 14.0, 3, upper=3.4)


# ---- the mine
    m.tris = 690


def spar(r, long, turn=(0, 0, 0), sides=5):
    return lathe([(r * 0.8, -0.1 * long), (r, long * 0.72), (0, long)], sides=sides, turn=turn)


GEM, GEM_TOP, GEM_LOW = "#6c5bc0", "#b9a8f0", "#3d3186"


def crystals(m, at, size, seed=0, turn=(0, 0, 0), count=4):
    rng = np.random.default_rng(seed)
    for i in range(count):
        long = size * (1.7 if i == 0 else rng.uniform(0.7, 1.25))
        one = spar(long * 0.15, long, (0, 24 * rng.uniform(0.7, 1.2) if i else 6, 0)).moved(turn=(0, 0, i * 137 + 20))
        m.add(one.moved(at, turn), GEM, top=GEM_TOP, low=GEM_LOW, patchy=0.1, sharp=15)


def Adit(m):
    """The mouth of the mine in a knee of the mountain, 9 wide and 10 high; amethysts sit in the rock round it, rails come out"""
    knee = [rock((-13, -8, 8), (22, 24, 30), 1), rock((13, -9, 9), (22, 24, 32), 2), rock((0, -10, 20), (30, 24, 18), 3)]
    skin = fused(knee, 1.0, 2)
    skin.V[:, 1] = np.where((np.abs(skin.V[:, 0]) < 4.6) & (skin.V[:, 2] < 10.5), np.minimum(skin.V[:, 1], -10), skin.V[:, 1])
    skin, joint = stones(skin, 8, 0.1, 0.12, 3)
    m.add(skin, "#978d7c", tris=220, top="#b9ae98", low="#5c5855", joint=joint, moss=SNOW, mossy=0.55, sharp=26)
    m.add(box((0, -5, 5), (9, 1, 11), 0), "#14110f", patchy=0)
    for x in (-4.4, 4.4):
        m.add(box((x, 4.6, 5), (1.3, 1.5, 11), 0, (0, x * 0.6, 0)), TIMBER, low=TIMBER_LOW, sharp=30)
    m.add(box((0, 4.8, 10.6), (12.4, 1.7, 1.5), 0), TIMBER, low=TIMBER_LOW, sharp=30)
    drift(m, (0, 4.8, 11.5), (6.3, 1.4, 0.9), 2, 24)
    m.glow(ball((3.1, 5.6, 8.4), (0.5, 0.5, 0.7), 1), WARM)
    for x in (-1.5, 1.5):  # rails
        m.add(box((x, 13, 0.3), (0.25, 24, 0.3), 0), "#565a60", patchy=0)
    for y in np.arange(3, 25, 3.6):
        m.add(box((0, y, 0.05), (4.6, 0.7, 0.4), 0), TIMBER_LOW, patchy=0)
    for i, (x, y, z, t) in enumerate(((-10, 4.5, 2, (-24, -14, 0)), (-14, 3, 11, (-30, -10, 0)), (12, 4, 1.5, (-22, 14, 0)), (13, 2, 13, (-28, 12, 0)))):
        crystals(m, (x, y, z), 3.6, i, t)
    m.tris = 680


def Cart(m):
    """A cart on rails, full of what the mountain gives; 5 long"""
    for s in (-1, 1):
        m.add(box((s * 1.5, 0, 2.2), (0.3, 5, 2.4), 0, (0, s * 10, 0)), "#7b5638", low=TIMBER_LOW, sharp=30)
        m.add(box((0, s * 2.4, 2.2), (3, 0.3, 2.4), 0), "#7b5638", low=TIMBER_LOW, sharp=30)
        for y in (-1.5, 1.5):
            m.add(drum((s * 1.5, y, 0.8), 0.75, 0.3, sides=6, turn=(0, 90, 0)), "#4b4e54", patchy=0)
    m.add(rock((0, 0, 3.1), (3, 4.6, 1.6), 3, cuts=20, detail=2), "#7d7468", tris=30, sharp=25)
    crystals(m, (0.2, 0.6, 3.4), 1.6, 2, count=3)
    crystals(m, (-0.4, -1.2, 3.4), 1.2, 4, count=2)
    m.tris = 205


def Spoil(m):
    """A heap of broken rock with crystals in it, 13 wide"""
    rng = np.random.default_rng(4)
    for i in range(10):
        a, d = i * 2.4, 5.4 * math.sqrt(i / 10)
        s = rng.uniform(2.8, 4.8)
        m.add(rock((d * math.cos(a), d * math.sin(a), 2.6 - d * 0.42), (s, s * 0.9, s * 0.8), i, cuts=12, detail=2), "#8f8574", tris=16, top=ROCK_TOP, low="#5f574d", moss=SNOW, mossy=0.8, sharp=25)
    crystals(m, (3.6, 3, 1.6), 2.4, 1, count=3)
    crystals(m, (-2.4, 4, 1.4), 1.8, 3, count=2)
    m.tris = 215


def Gem(m):
    """Amethysts on one foot, 17 tall; pale, to be tinted (World/Gather/Gems)"""
    for i, (x, y, r, h, tx, ty) in enumerate([(0, 0, 2.6, 17, 3, -4), (5, 1.5, 2.0, 10.5, -6, 24), (-4.6, 3, 1.9, 9.5, -14, -24), (-2, -5, 1.9, 11, 22, -8), (3, -4.6, 1.7, 8, 26, 16)]):
        m.add(spar(r, h, (tx, ty, i * 25), 6).moved((x, y, 0)), "#cfc8ec", top="#ffffff", low="#8f86bd", sharp=15)
    m.tris = 130


def Boulder(m):
    """A boulder of the mountain with snow on its back, 21 across and 14 tall"""
    skin, joint = stones(fine(rock((0, 0, 4), (20, 16, 15), 5, cuts=22), 0.9), 8, 0.1, 0.1, 4)
    m.add(skin, "#a39781", tris=170, top=ROCK_TOP, low="#6f6555", joint=joint, moss=SNOW, mossy=0.55, sharp=28)
    m.tris = 170


# ---- firs


def bough_tree(m, tall, wide, first, step, trunk_r, seed, load=(0.35, 1)):
    """Drooping boughs in whorls, each dark below and loaded with snow above"""
    rng = np.random.default_rng(seed)
    m.add(tube([(0, 0, -2), (0.2, 0, tall * 0.3), (0, 0.1, tall - 1)], [trunk_r, trunk_r * 0.8, 0.12], 5), TIMBER, low=TIMBER_LOW)
    V, T, C = [], [], []
    dark, mid, white, blue = linear(FIR_LOW), linear(FIR), linear(SNOW), linear("#c3d6ea")
    z, ring = first, 0
    while z < tall - 1.2:
        share = 1 - (z - first) / (tall - first)
        r = wide * share**0.85 + 0.5
        count = 4 + round(3 * share)
        for i in range(count):
            a = (i + 0.5 * (ring % 2) + rng.uniform(-0.15, 0.15)) * math.tau / count
            long, half, drop = r * rng.uniform(0.85, 1.12), r * rng.uniform(0.34, 0.44) + 0.4, r * rng.uniform(0.34, 0.5)
            o, s, up = np.array((math.cos(a), math.sin(a), 0)), np.array((-math.sin(a), math.cos(a), 0)), np.array((0, 0, 1.0))
            root = np.array((0, 0, z + rng.uniform(-0.3, 0.3)))
            k = len(V)
            mid_, tip = root + o * long * 0.55 - up * drop * 0.3, root + o * long - up * drop
            V += [root + up * 0.6, mid_ + up * 0.6, tip, mid_ + s * half - up * 0.8, mid_ - s * half - up * 0.8, root - up * 1.0]
            T += [(k, k + 3, k + 1), (k + 1, k + 3, k + 2), (k, k + 1, k + 4), (k + 1, k + 2, k + 4), (k + 5, k + 2, k + 3), (k + 5, k + 4, k + 2)]
            much = rng.uniform(*load)
            C += [dark + (white - dark) * much * 0.55, mid + (white - mid) * much, mid + (blue - mid) * much * 0.45, mid, mid, dark * 0.7]
        z += step * (0.45 + 0.75 * share)
        ring += 1
    m.add(Mesh(np.array(V), np.array(T), np.array(C), np.full(len(V), 35.0)))
    m.add(lathe([(0.5, 0), (0, 1.8)], (0, 0, tall - 1.2), 4), SNOW, sharp=88)
    m.shaded = 0.2


def Fir(m):
    """30 tall"""
    bough_tree(m, 30, 7.8, 4.2, 3.5, 1.0, 1)
    m.tris = 520


def FirYoung(m):
    """13 tall, for the edge of a wood"""
    bough_tree(m, 13, 4.2, 1.6, 2.6, 0.5, 4, (0.3, 0.9))
    m.tris = 180


# ---- along the ways and at the deeds


def Pole(m):
    """A way mark of the snow country, 8 tall"""
    m.add(tube([(0, 0, -1), (0.1, 0, 4), (0, 0.1, 8)], [0.36, 0.32, 0.28], 5), TIMBER, low=TIMBER_LOW, sharp=60)
    m.add(tube([(0, 0.02, 6.2), (0, 0.08, 7.0)], 0.36, 5, False), "#a5432f", patchy=0, sharp=60)
    m.add(ball((0, 0.1, 8.1), (0.5, 0.5, 0.4), 1), SNOW, tris=12, sharp=88)
    m.tris = 60


def WayCairn(m):
    """Flat stones laid on each other where a way crosses open snow, 7 tall"""
    for i, (z, s) in enumerate(((0.6, 6.4), (2.5, 5.0), (4.1, 3.8), (5.5, 2.6))):
        m.add(rock((0.25 * (i % 2), 0.2 * i - 0.3, z), (s, s * 0.86, 2.2), i + 2, detail=2, rough=0.03), "#a39781", tris=26, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.7, sharp=30)
    m.tris = 100


def course(m, r, z, h, count, seed, deep=2.6, top=None):
    """One ring of hewn stones"""
    rng = np.random.default_rng(seed)
    top = top or r
    m.add(lathe([(r - 0.9, z), (top - 0.9, z + h)], sides=count), JOINT, patchy=0)
    for i in range(count):
        a, w = (i + seed % 2 * 0.5 + rng.uniform(-0.07, 0.07)) * 360 / count, 2 * math.pi * r / count
        b = box((0, 0, 0), (w * 0.95, deep, h * 0.94), 0)
        b.V *= 1 + rng.uniform(-0.09, 0.04, b.V.shape)
        up = b.V[:, 2] > 0
        b.V[up, 0] *= top / r
        b.V[up, 1] += top - r
        m.add(b.moved((0, r - deep / 2, z + h / 2)).moved(turn=(0, 0, a)), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.8, sharp=28, seed=i)


def Bowl(m):
    """An old watch fire: a bowl of iron on a stone foot, 28 tall; to be stretched upwards"""
    course(m, 7.6, -3, 8.5, 6, 1, top=6.8)
    course(m, 6.0, 5.5, 9, 5, 2, top=5.4)
    course(m, 5.2, 14.5, 8.8, 5, 3, top=5.4)
    m.add(lathe([(0, 23), (5, 23), (9.4, 25.4), (10.2, 28), (9.2, 28), (8, 26.6), (0, 26.2)], sides=9), "#5b5450", low="#35302e", sharp=50)
    m.tris = 420


def Flame(m):
    """Fire, 14 tall, its foot at 0"""
    m.glow(lathe([(0, 0), (3.6, 1.2), (4.6, 4), (3.4, 7.6), (1.7, 10.4), (0.6, 13), (0, 14)], sides=6), "#ff9a3c")


def Heart(m):
    """The bright middle of a fire, 9 tall"""
    m.glow(lathe([(0, 0), (2.5, 1), (2.9, 3), (1.5, 6), (0, 9)], sides=6), "#ffe27a")


def Embers(m):
    """What lies in a fire bowl: pale logs and coal, 17 across, to be tinted"""
    for i in range(3):
        a = i * 1.05 + 0.3
        m.add(tube([(math.cos(a) * 7.4, math.sin(a) * 7.4, 0.4), (-math.cos(a) * 5, -math.sin(a) * 5, 3.4)], 1.2, 5), "#f0e8e0", sharp=30)
    m.add(lathe([(0, -1), (8, -0.6), (5, 1.2), (0, 2)], sides=8), "#ffffff", low="#c9c0bc", sharp=30)
    m.tris = 60


def Coal(m):
    """A glowing coal for a golem's hand, 1.2 across; its middle is at 0"""
    for i, (x, y, z) in enumerate([(0.32, 0.1, -0.24), (-0.32, -0.15, -0.2), (0.02, 0.34, -0.1), (0, -0.34, 0.1)]):
        m.add(rock((x, y, z), (0.62, 0.6, 0.5), i, detail=1), "#6b5a5c", top="#8f7a78", sharp=30, tris=20)
    m.glow(ball((0, 0, 0.04), 0.5, 1), "#ffab45")
    m.tris = 60
    m.tris = 60


def FirePit(m):
    """The herders' fire: a ring of stones, logs and embers, 17 across; two trunks to sit on"""
    for i in range(8):
        a = i * 0.785
        m.add(rock((math.cos(a) * 6.4, math.sin(a) * 6.4, 0.6), (4.6, 3.8, 3.2 + i % 3 * 0.6), i, detail=1), "#8f8574", top=SNOW, low="#5f574d", sharp=35, tris=16)
    for i in range(3):
        a = i * 2.094 + 0.6
        m.add(tube([(math.cos(a) * 4.6, math.sin(a) * 4.6, 0.6), (-math.cos(a) * 0.8, -math.sin(a) * 0.8, 5.4)], 0.75, 5), TIMBER_LOW, sharp=40)
    for s in (-1, 1):
        m.add(tube([(s * 12, -6, 0.9), (s * 12.6, 6, 1.0)], 1.4, 7), "#8a6547", top=SNOW, low=TIMBER_LOW, sharp=50)
    m.tris = 180


def IceBlock(m):
    """The ice that a house froze in: 34 across, 38 tall. To be seen through"""
    b = rock((0, 0, 14.5), (34, 33, 38), 12, cuts=26, detail=2, rough=0.02)
    m.add(b, "#a5d6ec", top="#e6f6fc", low="#5ca6cc", sharp=20, tris=100)
    m.tris = 100


def Snowslide(m):
    """What came down the slope and lies before a shaft, 36 across and 20 tall"""
    d = fused([ball((0, 0, 5), (16, 13, 14)), ball((11, 6, 2), (9, 8, 9)), ball((-10, 7, 2), (10, 9, 8)), ball((1, 12, 0), (11, 9, 7))], 2, 3)
    m.add(rough_(d, 6, 1.0), SNOW, low="#bfd6ec", sharp=60, patchy=0.03, tris=90)
    for i, (x, y, z, s) in enumerate(((9, 15, 1, 5), (-9, 15, 1, 4), (2, 19, 0.5, 3.4), (15, 9, 2, 3.6))):
        m.add(rock((x, y, z), (s, s, s * 0.8), i, detail=1), SNOW, low="#a9c6e2", sharp=26, tris=20)
    m.tris = 200


def Puff(m):
    """A soft lump 6 across, its middle at 0: wool at the shepherds' place"""
    m.add(crown((0, 0, 0), (3, 2.7, 2.4), 4, 7, 0.55, 0.16), "#fbfdff", low="#dbe6f2", sharp=85, patchy=0, tris=60)
    m.tris = 60
    m.shaded = 0.2


def Ramp(m):
    """A stretch of the giants' stair up the mountain: 34 wide, 40 long along Y, its middle at 0,0,0; one walks at 0.6"""
    rng = np.random.default_rng(1)
    m.add(box((0, 0, -4.4), (30, 41, 8), 0), ROCK_LOW, low=JOINT, patchy=0.2)
    for i in range(4):
        y = -15.2 + i * 10.1
        for x, w in ((-9.5 + i % 2 * 3, 15 + i % 2 * 5), (8.6 + i % 2 * 2, 17 - i % 2 * 5)):
            b = box((x, y, -1.2), (w, 9.7, 3.6), 0, (0, 0, rng.uniform(-1.5, 1.5)))
            b.V *= 1 + rng.uniform(-0.02, 0.02, b.V.shape)
            m.add(b, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.95, sharp=28, seed=i)
    for s in (-1, 1):
        d = fused([ball((s * 14.5, 0, 0), (3.2, 21, 2.4), 2)], 1.4, 1)
        m.add(rough_(d, 6, 0.8, 3 + s), SNOW, low=SNOW_LOW, sharp=85, patchy=0.03, tris=40)
    m.tris = 200


def Pier(m):
    """What carries the stair: 28 wide, 11 deep, 30 high, its foot at 0; to be stretched upwards"""
    rng = np.random.default_rng(3)
    for k in range(4):
        for x, w in ((-7 + k % 2 * 2.6, 13.5 + k % 2 * 4), (7.2 + k % 2 * 1.8, 13 - k % 2 * 4)):
            b = box((x, 0, 3.6 + k * 7.6), (w, 10.4, 7.3), 0)
            b.V *= 1 + rng.uniform(-0.03, 0.03, b.V.shape)
            m.add(b, ROCK, top=ROCK_TOP, low=ROCK_LOW, sharp=28, seed=k)
    m.tris = 100


# ---- what the giants left on the mountain


def Seat(m):
    """A giant's seat hewn from the living rock, 26 wide and 30 high, looking to the front, snow in its lap"""
    parts = [box((0, 1, 5), (25, 20, 11), 2), box((0, -8, 17), (24, 7, 28), 2, (6, 0, 0)), box((-11.5, 1, 12), (5, 17, 6), 1.5), box((11.5, 1, 12), (5, 17, 6), 1.5), rock((0, -4, 1), (34, 30, 12), 4)]
    skin, joint = stones(fused(parts, 0.9, 2), 9, 0.08, 0.05, 5)
    m.add(skin, ROCK, tris=250, top=ROCK_TOP, low=ROCK_LOW, joint=joint, moss=SNOW, mossy=0.8, sharp=34)
    drift(m, (2, 3, 10.4), (7.5, 6, 1.6), 3, 40)
    whole = fused(parts, 0.9, 1)
    for line in ([(0, 20), (0, 28)], [(-3.6, 24.5), (0, 28), (3.6, 24.5)]):
        m.glow(tube(laid(whole, line) + (0, 0.35, 0), 0.42, 4), "#7fe6f2")
    m.tris = 310


def IceGate(m):
    """A door for giants, 46 high: two pillars and a lintel, runes on them, and blue ice that has closed it"""
    left, right = [box((s * 17, 0, 18), (12, 13, 40), 2, (0, s * -2, 0)) for s in (-1, 1)]
    lintel = box((0, 0, 41), (52, 14, 11), 2, (0, 1.5, 0))
    for i, part in enumerate((left, right, lintel)):
        skin, joint = stones(rough_(fine(part, 1.3), 9, 0.9, i), 13, 0.08, 0.05, i)
        m.add(skin, ROCK, tris=92, top=ROCK_TOP, low=ROCK_LOW, joint=joint, moss=SNOW, mossy=0.75, sharp=34, seed=i)
        for line in (([(-17, 14), (-17, 27)], [(-20, 23), (-17, 27), (-14, 23)]), ([(17, 14), (20, 20), (17, 27), (14, 20), (17, 14)],), ())[i]:
            m.glow(tube(laid(skin, line) + (0, 0.5, 0), 0.5, 4), "#7fe6f2")
    ice(m, rough_(fine(box((0, -1, 17), (25, 6, 38), 0), 2.4), 8, 1.8, 3), tris=70, sharp=26)
    for i, x in enumerate((-10, -6, -1.5, 3, 7.5, 10.5)):
        ice(m, icicle((x, 5.4, 36), 1.5, 8 + (i * 5) % 9))
    drift(m, (0, 0, 47), (23, 6, 2.6), 4, 50)
    drift(m, (4, 6, -0.6), (17, 7, 4), 6, 40)
    m.tris = 600


def CairnFoot(m):
    """The masons' cairn at the pass, 36 tall in the end; its three parts are laid one after the other"""
    course(m, 11, -3, 9, 8, 1, 3.4, 9.6)


def CairnMiddle(m):
    course(m, 8.8, 0, 8, 7, 2, 3.2, 7.4)
    m.tris = 130


def CairnTop(m):
    course(m, 6.6, 0, 7, 6, 3, 3, 4.6)
    m.add(rock((0, 0, 9.4), (8.6, 7.4, 6), 5, detail=2), ROCK, tris=50, top=ROCK_TOP, low=ROCK_LOW, moss=SNOW, mossy=0.7, sharp=36)
    m.tris = 170


def CairnRune(m):
    """On its middle; white, to be tinted"""
    for line in ([(0, 0), (0, 6)], [(-2.6, 3.4), (0, 6), (2.6, 3.4)]):
        m.add(tube([(x, 0, z) for x, z in line], 0.4, 4), "#ffffff", patchy=0)
    m.shaded = 0
