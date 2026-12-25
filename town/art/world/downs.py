"""The Windy Downs: grain that waves, the giant's windmill and the small ones, poplars and trees bent by the wind, dry stone
walls, and what the wind plays with. Whatever streams or leans does so towards +Y: that is where the wind blows to."""
# set: WorldDowns
from model import *

ROUGH = "DryWall WallGap ThreshFloor MarbleRing".split()  # rough stone in the game (Plaster), the rest is smooth
from nature import leaf, limb, puff, trunk

ROOF, ROOF_TOP, ROOF_LOW = "#db5038", "#f5876a", "#a83a2a"
WOOD, WOOD_TOP, WOOD_LOW = "#b07e50", "#d8a874", "#7a5434"
CLOTH, PATCH = "#fbf3df", "#f0c878"
GOLD, GOLD_TOP, GOLD_LOW = "#eebb45", "#ffe28a", "#c08a2c"
HAY, HAY_TOP, HAY_LOW = "#f0c04e", "#ffe48e", "#c48f34"
LIT = "#ffd98a"
KITES = ["#ee5448", "#3f9fdc", "#ffc83c", "#7cc64f", "#a872dc", "#ff8fae", "#fffaf0"]
POPLAR = ("#62a83a", "#b8de58", "#3a803c")


def windy(mesh, amount, tall):
    """Leans with the wind, more and more towards the top"""
    out = mesh.copy()
    out.V[:, 1] += amount * (np.clip(mesh.V[:, 2] / tall, 0, None) ** 1.7)
    return out


def stone(m, mesh, size, tris, seed=0, mossy=0.55, voxel=None):
    skin, joint = stones(fused([mesh], voxel or size * 0.14, 1), size, seed=seed)
    m.add(skin, ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, joint=joint, sharp=50, tris=tris, mossy=mossy, seed=seed)


def wood(m, mesh, **how):
    m.add(mesh, WOOD, **{**dict(top=WOOD_TOP, low=WOOD_LOW, sharp=30), **how})


def beam(a, b, r, sides=5):
    return tube([a, b], r, sides)


# ---- grain


def GrainField(m):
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
    body = paint(Mesh(V, T), GOLD, sharp=85, patchy=0.1)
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


def LongGrass(m):
    """A wave of long dry grass, 24 wide, bowed and bent over by the wind"""
    rng = np.random.default_rng(8)
    for i in range(15):
        x = -11.5 + 23 * (i + 0.5) / 15 + rng.uniform(-0.5, 0.5)
        bow = math.cos(x / 24 * 2.4)
        h = 10 * (0.5 + 0.5 * bow) * rng.uniform(0.8, 1.15)
        y = bow * 4 - 3 + rng.uniform(-1, 1)
        side = rng.uniform(-0.25, 0.25) * h
        pts = [(x, y, -0.4), (x + side * 0.3, y + h * 0.16, h * 0.5), (x + side * 0.8, y + h * 0.5, h * 0.88), (x + side, y + h * 0.95, h * 0.9)]
        m.add(leaf(pts, [h * 0.085, h * 0.075, h * 0.05, 0.02], 0.5, 0.05, up=(0, -1, 0.3)), "#e8cb58", top="#fff0a2", low="#a8b046", sharp=40)
    m.tris = 170
    m.shaded = 0.25


# ---- mills


def mill(m, s, tris, seed, big):
    """The body of a windmill without its sails; at s = 1 it is the giant's, 101 tall, with the axle's end at (0, 21, 91)"""
    r0, r1, h = 25 * s, 15.2 * s, 85 * s
    r = lambda z: r0 + (r1 - r0) * z / h
    tower = lathe([(0, -9 * s), (r0 * 1.2, -9 * s), (r0 * 1.17, 2 * s), (r0 * 1.02, 9 * s), (r(30 * s), 30 * s), (r(60 * s) * 0.985, 60 * s), (r1, h), (0, h)], sides=28)
    tower = rough_(tower, 30 * s, 1.5 * s, seed)
    stone(m, tower, (14 if big else 16) * s, int(tris * 0.66), seed, mossy=0.5, voxel=(1.25 if big else 2.2) * s)
    # Cap: a red bonnet that looks a little too big, pulled forward over the axle
    cap = lathe([(0, 84 * s), (16.6 * s, 83.5 * s), (18.2 * s, 82 * s), (17.4 * s, 85.5 * s), (15 * s, 91 * s), (10.5 * s, 97 * s), (5 * s, 100.5 * s), (0, 101.5 * s)], sides=14)
    cap.V[:, 1] += 5 * s * np.clip((cap.V[:, 2] - 84 * s) / (17 * s), 0, 1) * (1 - np.clip((cap.V[:, 2] - 95 * s) / (6 * s), 0, 1)) * (cap.V[:, 1] > 0)
    cap.V[:, 0] *= 0.94
    m.add(rough_(cap, 8 * s, 0.5 * s, seed), ROOF, top=ROOF_TOP, low=ROOF_LOW, sharp=60, patchy=0.2)
    m.add(ball((0.6 * s, -1 * s, 102.3 * s), 1.6 * s, 1), "#ffd24a", patchy=0)
    wood(m, lathe([(15 * s, 81.5 * s), (18.6 * s, 82 * s), (18.6 * s, 83.4 * s), (15 * s, 83.6 * s)], sides=14))
    wood(m, beam((0, 6 * s, 91 * s), (0, 22.5 * s, 91 * s), 2.3 * s, 7))
    # Gallery
    wood(m, lathe([(r(31 * s) - s, 29.6 * s), (23.6 * s, 30.4 * s), (23.6 * s, 31.8 * s), (r(32 * s) - s, 31.9 * s)], sides=16))
    posts = 10 if big else 6
    for i in range(posts):
        a = (i + 0.5) * 2 * math.pi / posts
        x, y = 22.6 * s * math.cos(a), 22.6 * s * math.sin(a)
        wood(m, box((x, y, 33.6 * s), (1.1 * s, 1.1 * s, 3.8 * s), 0))
        if big:
            wood(m, beam((x * 0.98, y * 0.98, 30 * s), (x * 0.86, y * 0.86, 24 * s), 0.6 * s, 4))
    wood(m, lathe([(22.2 * s, 35.2 * s), (23.2 * s, 35.2 * s), (23.2 * s, 36 * s), (22.2 * s, 36 * s), (22.2 * s, 35.2 * s)], sides=16))
    # Door for a golem under a stone lintel, lit windows
    wood(m, box((0, r(11 * s) + 1.2 * s, 10 * s), (13 * s, 4 * s, 23 * s), 1.6 * s), low="#7a5030")
    m.add(box((0, r(22 * s) + 1.3 * s, 23 * s), (18 * s, 5 * s, 3.6 * s), 1.2 * s, (0, 3, 0)), ROCK_TOP, low=ROCK, moss=MOSS_TOP, sharp=40)
    m.glow(ball((3.6 * s, r(11 * s) + 3.4 * s, 11 * s), 0.9 * s, 1), LIT)
    windows = [(52, 26), (-46, 46), (28, 60), (138, 46), (-132, 62)] if big else [(40, 44), (-50, 62)]
    for a, z in windows:
        ra, out = math.radians(90 - a), r(z * s)
        at = (out * math.cos(ra), out * math.sin(ra), z * s)
        m.add(box(at, (7 * s, 2.6 * s, 9 * s), 1 * s, (0, 0, -a)), ROCK_TOP, low=ROCK_LOW, sharp=40)
        m.glow(box((at[0] * 1.045, at[1] * 1.045, z * s), (4.4 * s, 1.6 * s, 6.4 * s), 0.6 * s, (0, 0, -a)), LIT)
    m.tris = tris
    m.reach = 12 * s


def GiantMill(m):
    mill(m, 1, 2060, 4, True)


def SmallMill(m):
    """20 studs to the top of its cap; the axle ends at (0, 4.2, 18.2)"""
    mill(m, 0.2, 360, 9, False)


def Sails(m):
    """Four sails round an axle along Y, 10 long: turned about the axle by the game. One has lost half its cloth."""
    m.add(lathe([(0, -1.0), (0.75, -0.9), (0.85, 0.2), (0.5, 0.9), (0, 1.3)], sides=7, turn=(-90, 0, 0)), ROOF, top=ROOF_TOP, low=ROOF_LOW)
    for i in range(4):
        how = dict(turn=(0, 24 + i * 90, 0))
        bow = 0.5 if i % 2 else 0.25  # no two arms are quite straight
        wood(m, tube([(0, 0.35, 0), (bow * 0.3, 0.4, 5), (0, 0.3, 10)], [0.26, 0.2, 0.13], 4).moved(**how))
        panels = [(5.9, 9.7)] if i == 2 else [(2.0, 5.6), (5.9, 9.7)]
        for k, (a, b) in enumerate(panels):
            sag = 0.25
            pts = [(0.25, 0.3, a), (2.3, 0.3 + sag, a + 0.15), (2.45, 0.3 + sag, b - 0.1), (0.25, 0.3, b), (1.3, 0.3 + sag * 1.6, (a + b) / 2)]
            cloth = sheet(pts, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 0.1)
            m.add(cloth.moved(**how), PATCH if (i + k) % 3 == 0 else CLOTH, low="#eadfc2", patchy=0.15, seed=i * 2 + k, sharp=60)
        if i == 2:
            wood(m, box((2.3, 0.3, 3.8), (0.14, 0.14, 4.2), 0, (0, 6, 0)).moved(**how))
            m.add(sheet([(0.25, 0.3, 5.7), (1.5, 0.5, 5.2), (1.0, 0.45, 4.2), (0.25, 0.3, 4.6)], [(0, 1, 2, 3)], 0.08).moved(**how), PATCH, low="#d8aa5c")
        for z in (2.0, 5.75, 9.7):
            wood(m, box((1.3, 0.25, z), (2.6, 0.14, 0.18), 0).moved(**how))
    m.tris = 280
    m.shaded = 0.3


# ---- trees


def Poplar(m):
    """36 tall, pushed over a little by the wind"""
    trunk(m, [(0, 0, -1), (0, 0.6, 8), (0, 2.6, 20), (0, 6.2, 33)], 1.25, tris=50, roots=3)
    tufts = [((0.3, 0.9, 12.5), (4.0, 4.0, 6.2), 110), ((-0.3, 2.6, 20.5), (3.6, 3.5, 6.4), 110), ((0.2, 4.6, 28), (2.8, 2.9, 5.6), 90), ((0, 6.6, 33.6), (1.7, 1.9, 3.6), 50)]
    for i, (at, r, tris) in enumerate(tufts):
        m.add(puff(at, r, 20 + i, POPLAR, lumps=7, tris=tris))
    m.tris = 300


def BentTree(m):
    """36 tall: a tree that has given in to the wind, its crown streams away"""
    trunk(m, [(0, 0, -1), (0.4, 1.6, 9), (-0.3, 7, 19), (0, 16, 25.5), (0, 25, 28)], 2.1, tris=80, colour=BARK)
    limb(m, [(0, 4.5, 14.5), (4, 9, 18), (5.5, 15, 20)], 0.8, 0.35, BARK)
    limb(m, [(0, 2.6, 11), (-3.5, 3.4, 15), (-5, 6.5, 18)], 0.6, 0.2, BARK)
    tufts = [((0, 8.5, 28), (7.4, 8.2, 5.2), 150), ((-0.5, 18.5, 30.4), (6.4, 7.6, 4.4), 130), ((0.4, 28, 29.6), (4.4, 6, 3.2), 90), ((5.6, 17, 22.2), (3.8, 5, 2.8), 70), ((-5.2, 8, 19.6), (2.8, 3.4, 2.2), 50)]
    for i, (at, r, tris) in enumerate(tufts):
        m.add(puff(at, r, 40 + i, (LEAF, LEAF_TOP, LEAF_LOW), lumps=8, tris=tris))
    m.tris = 460


def KiteTree(m):
    """The Kite Tree: bare, old, 60 tall, full of what the wind brought. A ladder that is far too short leans on it."""
    bark = "#ab8a6e"
    trunk(m, [(2, 1, -2), (1, 0, 16), (-2.5, -1.5, 30), (-3, -4, 45)], 5.2, tris=130, colour=bark, roots=6, spread=1.2)
    limbs = [((-2, -1, 24), (-14, -5, 32), (-26, -14, 41)), ((0, 0, 22), (12, 6, 30), (20, 9, 43)), ((-2, -1, 27), (-5, -13, 36), (-13, -24, 45)), ((-2, -1, 28), (-3, 11, 38), (-11, 18, 50)), ((-3, -3, 37), (6, -9, 46), (11, -14, 56)), ((-3, -4, 42), (-9, -6, 51), (-13, -10, 61)), ((1, 0, 16), (9, -9, 20), (20, -15, 28))]
    rng = np.random.default_rng(6)

    def kite(at, size, pick, turn):
        d = size * 0.72
        pts = [(0, 0, d * 1.15), (d * 0.8, 0, 0.15 * d), (0, 0, -d), (-d * 0.8, 0, 0.15 * d), (0, 0.12 * size, 0.1 * d)]
        k = sheet(pts, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], 0.25).moved(at, turn)
        m.add(k, KITES[pick % 7], top=KITES[(pick + 2) % 7], low=KITES[pick % 7], patchy=0.2, sharp=20)
        tail = [np.array(at) + (0, 0, -d)]
        for b in range(3):
            tail.append(tail[-1] + (rng.uniform(-1, 1) * size * 0.2, size * 0.35, -size * (0.45 if b != 1 else 0.1)))
        m.add(tube(curve(tail, 5), [0.3, 0.25, 0.3, 0.2, 0.12], 3), KITES[(pick + 2) % 7], patchy=0)

    for i, (a, b, c) in enumerate(limbs):
        thick = 1.9 if i < 4 else 1.5
        limb(m, [a, b, c], thick, thick * 0.4, bark, count=5)
        a, b, c = (np.array(p, float) for p in (a, b, c))
        side = np.array((c[1] - b[1], b[0] - c[0], 5.0))
        side = side / np.linalg.norm(side)
        twig = b + (c - b) * 0.5 + side * 9
        limb(m, [b + (c - b) * 0.3, b + (c - b) * 0.42 + side * 4, twig], thick * 0.4, 0.2, bark, sides=4, count=3)
        kite(c + (0, 0, 1), rng.uniform(6, 9), i, (rng.uniform(-25, 10), rng.uniform(-28, 28), i * 75))
        kite(twig, rng.uniform(4, 6), i + 3, (rng.uniform(-25, 10), 35, i * 75 + 57))
    # The biggest one belonged to a giant. It still pulls.
    kite((-6, -7, 67), 17, 6, (-20, 12, 70))
    m.add(tube([(-3, -4, 45), (-4.4, -5.4, 53), (-6, -7, 58)], 0.3, 3), CLOTH)
    # One that got no farther than the ground, a reel, the ladder
    kite((15, -9, 2.6), 7, 4, (-62, 12, 30))
    wood(m, lathe([(0, 0), (1.6, 0), (1.6, 0.45), (1, 0.5), (1, 1.9), (1.6, 1.95), (1.6, 2.4), (0, 2.4)], (10, 13, 0), 8))
    for y in (-0.7, 0.7):
        m.add(beam((9.4, -1 + y, 0), (6.2, -0.6 + y, 11), 0.3, 4), "#f4e4bc", low="#c8b080")
    for k in range(1, 6):
        m.add(box((9.4 - 3.2 * k / 6, -0.8, 11 * k / 6), (0.3, 1.5, 0.3), 0), "#f4e4bc")
    m.tris = 770
    m.reach = 6


# ---- walls


def DryWall(m):
    """20 long along Y, 4 tall: stones without mortar, cap stones on edge, never level"""
    rng = np.random.default_rng(2)
    parts = [box((0, 0, 1.3), (2.5, 20.6, 4.2), 0.5)]
    for i in range(11):
        y = -9.4 + i * 1.88
        parts.append(rock((rng.uniform(-0.15, 0.15), y, 3.5 + 0.35 * math.sin(i * 1.3) + rng.uniform(-0.2, 0.2)), (2.3, 2.0, rng.uniform(1.5, 2.3)), i, cuts=8, detail=2))
    for i in range(5):
        parts.append(rock((rng.choice((-1.3, 1.3)), rng.uniform(-9, 9), 0.4), (1.6, 2.2, 1.4), 30 + i, cuts=8, detail=2))
    stone(m, merged(*parts), 1.75, 250, 3, mossy=0.62, voxel=0.24)
    m.tris = 220
    m.reach = 1.5


def WallGap(m):
    """Where the wall has fallen: 20 long, low heaps and stones that rolled away"""
    rng = np.random.default_rng(4)
    parts = [box((0, -7.5, 0.9), (2.4, 5.6, 3.2), 0.5), box((0, 8.2, 0.5), (2.4, 4.2, 2.4), 0.5), box((0, 0, 0), (2.8, 12, 1.2), 0.4)]
    for i in range(7):
        parts.append(rock((rng.uniform(-2.6, 2.6), rng.uniform(-5, 6), 0.45), (rng.uniform(1.3, 2), rng.uniform(1.3, 2), 1.3), 50 + i, cuts=8, detail=2))
    stone(m, merged(*parts), 1.75, 150, 5, mossy=0.5, voxel=0.24)
    m.tris = 150
    m.reach = 1.5


def ThreshFloor(m):
    """A round threshing floor, 22 in radius: a ring of flat stones round swept chalk"""
    ring = lathe([(23.4, -3), (22.6, 0.5), (20.6, 1.15), (16, 1.05), (14.8, 0.2)], sides=18)
    # Every other stone lies a little higher
    ring.V[:, 2] += np.where(ring.V[:, 2] > 0.3, 0.3 * np.sin(np.arctan2(ring.V[:, 1], ring.V[:, 0]) * 9 + 0.8), 0)
    m.add(rough_(ring, 3, 0.35, 7), ROCK, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS_TOP, mossy=0.93, sharp=30, patchy=0.3)
    m.add(rough_(lathe([(15.4, 0.1), (9, 0.3), (0, 0.34)], sides=18), 5, 0.08, 1), "#f0dfae", top="#fbf0cc", low="#dcc48e", sharp=80)
    m.tris = 260
    m.reach = 2


# ---- what the giants and the tiny people left


def Scarecrow(m):
    """A giant made it, 46 tall. The birds like it."""
    wood(m, tube([(0, 0, -2), (0.4, 0, 18), (0, 0, 36)], [1.5, 1.3, 1.1], 6))
    wood(m, tube([(-17.5, 0, 27.4), (0, 0.4, 29.2), (17.5, 0, 30.6)], [0.9, 1.1, 0.9], 5))
    coat = fused([box((0, 0, 23), (15, 5.4, 15.5), 2.2, (0, 0, 3)), box((-11.5, 0, 27.6), (10.5, 4.6, 5.6), 1.6, (0, -5, 0)), box((11.5, 0, 29.6), (10.5, 4.6, 5.6), 1.6, (0, -5, 0)), box((-3, 0.4, 13.5), (6, 4.6, 5), 1.4, (0, 8, 0)), box((4, 0.2, 14.2), (6.4, 4.6, 5), 1.4, (0, -12, 0))], 0.7)
    coat = rough_(coat, 5, 0.6, 2)
    coat.V[:, 1] += 1.6 * np.clip((24 - coat.V[:, 2]) / 12, 0, 1) ** 2  # the hem flaps
    m.add(coat, "#e2583e", top="#f98d6c", low="#b0402e", sharp=70, tris=230, patchy=0.3)
    m.add(box((-3.4, 2.9, 21.5), (4, 0.5, 4.4), 0.2, (0, 8, 0)), "#4a9ad4", patchy=0)
    m.add(box((3, 2.9, 26.5), (3, 0.5, 3), 0.2, (0, -14, 0)), "#ffc83c", patchy=0)
    head = rough_(ball((0, 0, 37.2), (5.6, 5.4, 5.8), 2), 3, 0.5, 4)
    m.add(head, HAY, top=HAY_TOP, low=HAY_LOW, sharp=80, tris=90)
    for x in (-2, 2.1):
        m.add(ball((x, 5.0, 38.2), (0.9, 0.5, 1.0 if x < 0 else 0.7), 1), "#3a3230", patchy=0)
    m.add(tube([(-2.6, 5.2, 35.6), (0, 5.6, 34.6), (2.8, 5.2, 36)], 0.3, 3), "#3a3230", patchy=0)
    hat = lathe([(0, 41), (9.8, 40.2), (10, 40.9), (5.4, 41.8), (4.6, 45.4), (2.4, 46.6), (0, 46.8)], sides=10, turn=(8, 6, 0))
    hat.V[:, 2] += -1.2 * np.abs(hat.V[:, 0] / 10) ** 2 + 2.6
    hat.V[:, 1] -= 2.4
    m.add(rough_(hat, 4, 0.3, 1), "#d99a3c", top="#f6c865", low="#b0762c", sharp=60)
    rng = np.random.default_rng(1)
    for x, z in ((-17.5, 27.4), (17.5, 30.6), (-2, 10.5), (3.5, 11)):
        for k in range(4):
            d = np.array((np.sign(x) * (1.5 if abs(x) > 10 else 0.2) + rng.uniform(-0.8, 0.8), rng.uniform(0.2, 1.6), rng.uniform(-1.4, 0.3) - (0 if abs(x) > 10 else 1.2)))
            m.add(tube([(x, 0, z), np.array((x, 0, z)) + d * 2.4], [0.4, 0.1], 3), HAY, low=HAY_LOW)
    for x in (-15, -12, 14):
        z = 29.2 + x * 0.09 + 1.5
        m.add(ball((x, 0, z), (0.9, 1.3, 0.95), 1), "#3e3a46", top="#5a5666", patchy=0)
        m.add(lathe([(0, 0), (0.3, 0.2), (0, 1)], (x, 1.0, z + 0.5), 3, (-80, 0, 0)), "#e0a23c", patchy=0)
    m.tris = 430
    m.reach = 5


def Harp(m):
    """A giant's wind harp, 62 tall: two posts 46 apart that lean together under a bowed beam, strings that the wind plays"""
    hw = dict(top="#e6b67c", low="#8a5c3a", sharp=40)
    m.add(tube(curve([(-27, 0, -6), (-25.8, 0.6, 22), (-23, 0, 50)], 5), [4.0, 3.7, 3.4, 3.2, 3.0], 7), "#c48c58", **hw)
    m.add(tube(curve([(27, 0, -6), (25.6, -0.5, 18), (23, 0, 38)], 5), [4.0, 3.7, 3.4, 3.2, 3.0], 7), "#c48c58", **hw)
    m.add(tube(curve([(-25, 0, 49), (-17, 0, 56), (-6, 0, 60), (4, 0, 58.5), (12, 0, 54), (20, 0, 45), (25, 0, 37)], 9), [2.7, 2.7, 2.6, 2.5, 2.4, 2.4, 2.3, 2.2, 2.2], 6), "#c48c58", **hw)
    for x, z, r in ((-25, 51.5, 5), (25, 38.6, 4.2)):
        scroll = rough_(ball((x, 0, z), r, 2), 4, 0.4, int(z))
        m.add(scroll, "#f6be42", top="#ffe48a", low="#c48c2c", sharp=80, tris=70, patchy=0.2)
    for i, (x, z) in enumerate([(-18, 53), (-12, 56.5), (-6, 59.5), (0, 58), (6, 56), (12, 53.5), (18, 46)]):
        m.glow(tube([(x * 0.92, 0, -1.5), (x, 0, z)], 0.36, 3, False), KITES[i % 6])
        m.add(rock((x * 0.92, 0, 0.5), (2.6, 2.6, 2.4), i, cuts=8, detail=1), "#f6be42", top="#ffe48a", low="#c48c2c")
    m.tris = 330
    m.reach = 6


def Sheep(m):
    """4 long, looks along +Y. White: tint the odd dark one."""
    wool = fused([ball((0, -0.75, 2.0), (1.3, 1.4, 1.25), 2), ball((0, 0.6, 2.1), (1.2, 1.3, 1.2), 2), ball((0, -2.0, 2.3), 0.45, 1), ball((0, 1.6, 2.75), (0.7, 0.6, 0.6), 1)], 0.22)
    m.add(rough_(wool, 0.7, 0.12, 3), "#fffaf0", top="#ffffff", low="#e2d9c6", sharp=85, tris=110, patchy=0.06)
    dark = "#4e4246"
    m.add(lathe([(0, 0), (0.42, 0.15), (0.5, 0.7), (0.36, 1.25), (0, 1.4)], (0, 1.65, 2.5), 6, (-105, 0, 0)), dark, top="#6a5c5e")
    for x in (-1, 1):
        m.add(lathe([(0, 0), (0.2, 0.2), (0, 0.75)], (x * 0.4, 1.9, 2.75), 3, (0, x * 100, 0)), dark)
        for y in (-1.3, 0.9):
            m.add(box((x * 0.55, y, 0.5), (0.34, 0.34, 1.3), 0.08), dark)
    m.tris = 190


def Pen(m):
    """A round sheep fold, 13 in radius, of hurdles; the gate stands open to +X"""
    rng = np.random.default_rng(3)
    posts = 9
    at = lambda i: np.array((13 * math.cos(i / posts * 2 * math.pi), 13 * math.sin(i / posts * 2 * math.pi), 0))
    for i in range(posts):
        p = at(i) + (0, 0, -0.6)
        wood(m, tube([p, p + (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 4.2)], [0.45, 0.36], 5))
        if i != 0:
            q = at(i + 1)
            for z in (1.3, 2.7):
                wood(m, tube([at(i) + (0, 0, z + rng.uniform(-0.2, 0.2)), (at(i) + q) / 2 * 1.02 + (0, 0, z - 0.15), q + (0, 0, z + rng.uniform(-0.2, 0.2))], 0.22, 4))
    gate = at(1)
    wood(m, box(gate + (3.2, -2.6, 1.9), (0.3, 6.4, 2.6), 0.05, (0, 0, 52)))
    m.tris = 220
    m.reach = 2


def WoolSack(m):
    """A sack of wool as big as a house to the tiny people: 6 wide, tied at the top"""
    sack = lathe([(0, 0), (2.6, 0), (3.2, 1.2), (3.1, 3.2), (2.0, 4.6), (0.7, 5.2), (1.1, 5.9), (0, 5.8)], sides=9)
    m.add(rough_(sack, 2.2, 0.35, 2), "#f2dfb4", top="#fff4d6", low="#cdb486", sharp=80, patchy=0.2)
    m.add(lathe([(0.7, 5.0), (0.95, 5.1), (0.95, 5.4), (0.7, 5.5)], sides=6), ROOF, patchy=0)
    m.add(rough_(ball((0.4, 0.2, 6.2), (1.1, 1.0, 0.7), 1), 0.5, 0.15, 1), "#fffaf0", low="#d8cfbc", sharp=85)
    m.tris = 125


def HayStack(m):
    """A hay stack 9 tall, round and a little askew, with a pole through it"""
    stack = lathe([(0, -0.4), (3.5, -0.4), (4.0, 1.4), (3.8, 4.0), (2.9, 6.4), (1.3, 8.2), (0, 8.8)], sides=10)
    stack = rough_(stack, 2.5, 0.4, 3)
    stack.V[:, 1] += 0.5 * (stack.V[:, 2] / 9) ** 2
    m.add(stack, HAY, top=HAY_TOP, low=HAY_LOW, sharp=75, patchy=0.22)
    wood(m, beam((0, 0.4, 7.6), (0.3, 0.9, 10.4), 0.22, 4))
    rng = np.random.default_rng(2)
    for k in range(6):
        a = k * 1.05
        p = np.array((3.6 * math.cos(a), 3.6 * math.sin(a), rng.uniform(0.2, 3)))
        m.add(tube([p * (0.9, 0.9, 1), p + (math.cos(a) * 0.9, math.sin(a) * 0.9 + 0.5, -0.5)], [0.2, 0.05], 3), HAY_TOP, low=HAY)
    m.tris = 150


def Bale(m):
    """A rolled bale, 1 in radius, lying along X"""
    roll = lathe([(0, -0.86), (0.5, -0.9), (0.93, -0.84), (1.0, -0.6), (1.02, 0.6), (0.93, 0.84), (0.5, 0.9), (0, 0.86)], (0, 0, 0.95), 10, (0, 90, 0))
    m.add(rough_(roll, 0.6, 0.05, 1), HAY, top=HAY_TOP, low=HAY_LOW, sharp=60, patchy=0.2)
    c, v = m.parts[-1].C, m.parts[-1].V
    end = (np.abs(v[:, 0]) > 0.8) & (np.hypot(v[:, 1], v[:, 2] - 0.95) < 0.7)
    c[end] = c[end] * 0.72
    m.tris = 100


def ChalkStroke(m):
    """A stroke of a chalk figure: 12 long along Y, 5.4 wide, cut through the turf"""
    stroke = rough_(box((0, 0, -0.3), (5.2, 13.6, 2.0), 0.7, segments=2), 3, 0.3, 2)
    m.add(stroke, "#f1ede0", top="#fdfbf2", low="#c9c7ac", sharp=80, patchy=0.05)
    m.tris = 60
    m.shaded = 0.2


def Flag(m):
    """A pole 17 tall with a long pennant that streams with the wind. White cloth: tint it."""
    m.add(tube([(0, 0, -0.5), (0.15, 0, 9), (0, 0, 17)], [0.34, 0.28, 0.2], 4), "#fbf0d8", low="#c8b48c")
    m.add(ball((0, 0, 17.2), 0.42, 1), "#ffd24a", patchy=0)
    pts, faces = [], []
    for i, y in enumerate((0, 2.6, 5.2, 7.6, 9.6)):
        sway, half = 0.55 * math.sin(i * 1.7), 2.2 * (1 - i / 5.2)
        pts += [(sway, y, 14.4 + half - 0.1 * i * i * 0.3), (sway, y, 14.4 - half - 0.1 * i * i * 0.3)]
    faces = [(i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1) for i in range(4)]
    m.add(sheet(pts, faces, 0.1), "#ffffff", low="#d9d9d9", patchy=0.1, sharp=70)
    m.tris = 90
    m.shaded = 0.3


def WindSock(m):
    """A pole 17 tall with a striped sock that the wind fills"""
    m.add(tube([(0, 0, -0.5), (-0.15, 0, 9), (0, 0, 16.6)], [0.38, 0.3, 0.22], 4), "#fbf0d8", low="#c8b48c")
    sock = lathe([(1.45, 0), (1.3, 2.9), (1.05, 5.6), (0.8, 8.2), (0.5, 10.4)], sides=7, turn=(-90, 0, 0))
    sock.V[:, 2] -= 0.022 * sock.V[:, 1] ** 2
    sock = sock.moved((0, 0.3, 16.4))
    m.add(sock, CLOTH, sharp=80, patchy=0)
    c, v = m.parts[-1].C, m.parts[-1].V
    red = (np.floor((v[:, 1] + 1.2) / 2.75) % 2) == 0
    c[red] = linear("#f05a40")
    m.tris = 110
    m.shaded = 0.3


def Kite(m):
    """A kite 6 across, its face to +Y, with a tail of bows. White with pale quarters: tint it."""
    d = 3.0
    pts = [(0, 0, d * 1.2), (d * 0.85, 0, 0.2 * d), (0, 0, -d * 1.1), (-d * 0.85, 0, 0.2 * d), (0, 0.5, 0.2 * d)]
    for i, f in enumerate([(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]):
        m.add(sheet(pts, [f], 0.12), "#ffffff" if i % 2 == 0 else "#d8cfc0", patchy=0, sharp=10)
    m.add(tube(curve([(0, 0, -d * 1.1), (0.5, -0.8, -5), (-0.4, -1.4, -6.6), (0.3, -2.4, -8.6)], 6), 0.14, 3), "#ffffff", patchy=0)
    for z, y, x in ((-5, -0.8, 0.5), (-6.6, -1.4, -0.4), (-8.4, -2.3, 0.3)):
        m.add(sheet([(x - 0.8, y, z + 0.35), (x, y, z), (x + 0.8, y, z + 0.4), (x + 0.8, y, z - 0.4), (x - 0.8, y, z - 0.35)], [(0, 1, 4), (1, 2, 3)], 0.08), "#e9dcc4", patchy=0)
    m.tris = 90
    m.shaded = 0.2


def Blanket(m):
    """A picnic blanket 7 by 7 with a stripe, a basket on it"""
    cloth = rough_(box((0, 0, 0.12), (7, 7, 0.3), 0.1, segments=1), 2, 0.12, 1)
    m.add(cloth, "#ee5a48", top="#ff8f78", sharp=70, patchy=0.1)
    m.add(box((0, 0, 0.2), (7.1, 2.2, 0.28), 0.05), CLOTH, patchy=0.05)
    m.add(lathe([(0, 0.3), (0.8, 0.3), (1.0, 1.2), (0, 1.3)], (1.8, 1.6, 0), 6), "#d0a055", top="#f0cc84", low="#96703c")
    m.tris = 80
    m.shaded = 0.3


def Sheaf(m):
    """A bound sheaf of wheat, 6 tall, its ears spread at the top"""
    m.add(lathe([(0, -0.3), (1.9, -0.3), (1.35, 1.6), (1.0, 2.9), (1.7, 4.4), (0, 4.9)], sides=8), GOLD, top=GOLD_TOP, low=GOLD_LOW, sharp=30, patchy=0.25)
    m.add(lathe([(1.0, 2.5), (1.28, 2.6), (1.28, 3.1), (1.0, 3.2)], sides=8), "#e2583e", patchy=0)
    for k in range(9):
        a, r = k * 0.7, 1.5 if k < 7 else 0.4
        x, y = r * math.cos(a), r * math.sin(a)
        m.add(lathe([(0.42, 0), (0.3, 1), (0, 1.9)], (x, y, 4.1), 3, (-math.sin(a) * 24, math.cos(a) * 24, k * 40)), "#ffdc70", top="#fff2b4", low=GOLD)
    m.tris = 110


def Heap(m):
    """A heap of threshed grain, 2 in radius"""
    heap = rough_(lathe([(0, -0.4), (2.1, -0.4), (1.7, 0.3), (0.9, 1.2), (0.3, 1.65), (0, 1.7)], sides=9), 1, 0.12, 2)
    m.add(heap, "#ffcf52", top="#ffec9c", low="#e0a43a", sharp=80)
    m.tris = 60


def folk(m, coat, pale):
    """One of the tiny people, 6 tall, with a straw hat and a crook"""
    m.add(lathe([(0, 0), (1.45, 0), (1.35, 0.6), (0.95, 2.6), (0.55, 3.7), (0, 3.9)], sides=8), coat, top=pale, sharp=70)
    m.add(ball((0, 0.05, 4.5), (0.95, 0.92, 0.95), 1), "#ffd9b0", low="#f0b98c", sharp=85)
    m.add(ball((0, 1.0, 4.4), 0.2, 1), "#ffb48e", tris=8, patchy=0)
    m.add(lathe([(0, 4.95), (1.95, 4.85), (0.95, 5.25), (0.8, 5.9), (0, 6.1)], sides=8, turn=(0, 5, 0)).moved((-0.4, 0, 0)), HAY, top=HAY_TOP, low=HAY_LOW, sharp=50)
    for x in (-1, 1):
        m.add(tube([(x * 0.7, 0, 3.2), (x * 1.5, 0.5, 2.4)], [0.36, 0.28], 4), coat, top=pale)
    wood(m, tube([(1.7, 0.6, 0), (1.7, 0.6, 5.6), (1.9, 1.0, 6.4), (2.0, 1.6, 6.1)], 0.15, 3))
    m.tris = 125
    m.shaded = 0.3


def Shepherd(m):
    folk(m, "#e8553f", "#ff9478")


def Shepherdess(m):
    folk(m, "#3f94d6", "#8cc8f4")


def Shorn(m):
    """The sheep that was shorn: pink, thin and not pleased. 4 long"""
    pink = "#ffa898"
    m.add(lathe([(0, -1.6), (0.55, -1.4), (0.72, -0.3), (0.6, 0.9), (0.3, 1.5), (0, 1.6)], (0, -0.3, 1.9), 7, (-90, 0, 0)), pink, top="#ffc8bc", low="#ee8a7e", sharp=85)
    m.add(tube([(0, 0.8, 2.1), (0, 1.5, 3.1)], [0.42, 0.34], 5), pink, low="#ee8a7e")
    m.add(lathe([(0, 0), (0.42, 0.15), (0.5, 0.7), (0.36, 1.25), (0, 1.4)], (0, 1.2, 3.4), 6, (-105, 0, 0)), "#5a4a50", top="#7a686c")
    m.add(ball((0, 1.35, 3.9), 0.5, 1), "#ffffff", tris=20, sharp=85)
    for x in (-1, 1):
        m.add(lathe([(0, 0), (0.2, 0.2), (0, 0.8)], (x * 0.4, 1.5, 3.6), 3, (0, x * 120, 0)), "#5a4a50")
        for y in (-1.4, 0.7):
            m.add(box((x * 0.42, y, 0.7), (0.26, 0.26, 1.6), 0), "#5a4a50")
    m.tris = 130


def Marble(m):
    """A glass marble 2 across, its middle at 1 up: white with a swirl, to be tinted"""
    b = paint(ball((0, 0, 1), 1, 3), "#ffffff", patchy=0, sharp=85)
    x, y, z = b.V[:, 0], b.V[:, 1], b.V[:, 2] - 1
    band = np.sin(np.arctan2(y, x) * 2 + z * 3.4)
    b.C[band > 0.35] = linear("#8a7cc0")
    b.C[band < -0.72] = linear("#c8dcff")
    b.C[(x - 0.35) ** 2 + (y - 0.45) ** 2 + (z - 0.75) ** 2 < 0.12] = linear("#ffffff")
    m.add(b)
    m.shaded = 0.18
    m.tris = 220


def MarbleRing(m):
    """A trodden round floor, 21 in radius, with the line that giants drew round it with a stick, and small stones at its rim"""
    floor = lathe([(23.4, -2.4), (22.2, 0), (9, 0.3), (0, 0.3)], sides=18)
    m.add(rough_(floor, 6, 0.08, 1), "#f0d99a", top="#fbeabc", low="#dcbc74", sharp=85)
    a = np.linspace(0.2, 2 * math.pi - 0.05, 19)
    m.add(tube([(20 * math.cos(t), 20 * math.sin(t), 0.12) for t in a], 0.6, 3), "#fffaf0", low="#e8dcb8", patchy=0)
    m.tris = 240
    m.shaded = 0.2


def Parasol(m):
    """A shepherd's parasol, 9 tall and 13 across, faded yellow with a red crown"""
    wood(m, tube([(0, 0, 0), (0.2, 0, 5), (0, 0, 9.6)], 0.3, 4))
    top = lathe([(6.6, 7.4), (4.6, 8.5), (3.3, 8.9), (0, 9.6), (0, 9.3), (3.3, 8.6), (4.6, 8.2), (6.6, 7.2)], sides=10, turn=(5, 3, 0))
    top.V[:, 2] -= 0.35 * np.cos(np.arctan2(top.V[:, 1], top.V[:, 0]) * 10) * (np.hypot(top.V[:, 0], top.V[:, 1]) > 6)
    m.add(top, "#ffcb42", top="#ffe482", low="#dca234", sharp=30, patchy=0.1)
    c, v = m.parts[-1].C, m.parts[-1].V
    c[np.hypot(v[:, 0], v[:, 1]) < 3.6] = linear("#ee5a48")
    m.tris = 110
    m.shaded = 0.4
