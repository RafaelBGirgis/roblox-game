# set: WorldShallows
"""The Coral Shallows: the coral gate, coral families to be tinted, sandcastles, shells, the lighthouse, toys of the tiny people."""
from model import *
from model import _noise

SAND, SAND_TOP, SAND_LOW = "#e2c89a", "#f3e4c0", "#b99668"
STONE, STONE_TOP, STONE_LOW = "#c9bcae", "#e6dccd", "#8f8072"  # pale coral stone
PINK, PEACH, LILAC, CREAM = "#e09a92", "#e8b486", "#b7a2cc", "#f4ead8"
WHITE, WHITE_LOW = "#f1e9df", "#b3a296"  # what is tinted in the world
WOOD, WOOD_LOW, DRIFT = "#9a7650", "#5a4230", "#c9bba4"
RED, BLUE, GOLD = "#cf5f50", "#6f9fc4", "#e6bd62"


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[:, None]


def wobbly(mesh, amount, waves=5, seed=0):
    out = mesh.copy()
    a = np.arctan2(out.V[:, 1], out.V[:, 0])
    out.V[:, :2] *= (1 + amount * np.sin(a * waves + seed) + amount * 0.5 * np.sin(a * 2 + seed * 3))[:, None]
    return out


def onto(mesh, p, n):
    """The mesh with its Z along n, at p"""
    n = np.asarray(n, float) / np.linalg.norm(n)
    a = np.cross(n, (0, 0, 1) if abs(n[2]) < 0.9 else (1, 0, 0))
    a /= np.linalg.norm(a)
    out = mesh.copy()
    out.V = mesh.V @ np.array((a, np.cross(n, a), n)) + np.asarray(p, float)
    return out


def scallop(size, ribs=7, fine_=3, rows=5, thick=None, colours=(PINK, CREAM), deep=0.16):
    """A fan shell standing on its hinge at 0, 0, 0, hollow to the front (+Y); painted in stripes"""
    spread, na = 1.15, ribs * fine_ + 1
    P, F = [], []
    for i in range(na):
        a = -spread + 2 * spread * i / (na - 1)
        long = size * (0.95 - 0.2 * (a / spread) ** 2)
        ridge = math.cos(i / (na - 1) * ribs * 2 * math.pi)
        for j in range(rows):
            t = j / (rows - 1)
            r = long * (0.08 + 0.92 * t) * (1 + 0.035 * ridge * t)
            P.append((r * math.sin(a), -size * deep * math.sin(t * 2.6) - ridge * size * 0.018 * t, r * math.cos(a)))
    for i in range(na - 1):
        for j in range(rows - 1):
            k = i * rows + j
            F.append((k, k + rows, k + rows + 1, k + 1))
    out = sheet(P, F, thick or size * 0.035)
    out = paint(out, colours[0], top=colours[1], sharp=50, patchy=0.06)
    a = np.arctan2(out.V[:, 0], np.maximum(out.V[:, 2], 1e-6))
    stripe = 0.5 + 0.5 * np.cos((a + spread) / (2 * spread) * ribs * 2 * math.pi)
    out.C = mix(out.C, linear(colours[1]), stripe * 0.75)
    out.C *= (0.72 + 0.28 * np.clip(np.linalg.norm(out.V, axis=1) / size * 1.6, 0, 1))[:, None]
    return out


def whelk(size, colours=(CREAM, PINK), sides=9):
    """A cone of whorls, its mouth end at 0 and its point `size` up along Z"""
    prof, z, r = [(0, 0)], 0.0, size * 0.36
    for k in range(5):
        h = size * 0.3 * 0.78**k
        prof += [(r * 0.86, z + h * 0.08), (r, z + h * 0.5), (r * 0.8, z + h * 0.95)]
        z, r = z + h, r * 0.72
    prof.append((0, z + size * 0.04))
    out = paint(wobbly(lathe(prof, sides=sides), 0.04, 3), colours[0], top=CREAM, sharp=70, patchy=0.05)
    band = 0.5 + 0.5 * np.sin(np.log(np.maximum(1 - out.V[:, 2] / (z * 1.25), 0.02)) / math.log(0.78) * 2 * math.pi + np.arctan2(out.V[:, 1], out.V[:, 0]))
    out.C = mix(out.C, linear(colours[1]), band * 0.6)
    lip = paint(lathe([(0, 0), (size * 0.2, 0.02), (size * 0.24, size * 0.1), (0, size * 0.06)], sides=7).moved((size * 0.2, 0, size * 0.03), (0, 70, 0)), "#e7a39a", patchy=0)
    return merged(out, lip)


def star(size, colour=PEACH, seed=0, lift=0.0):
    """Five fat arms, lying flat"""
    out = ball((0, 0, 0), 1, 2)
    a = np.arctan2(out.V[:, 1], out.V[:, 0])
    arm = np.abs(np.cos(2.5 * a + seed)) ** 2.2
    out.V[:, :2] *= (0.3 + 0.75 * arm)[:, None]
    far = np.linalg.norm(out.V[:, :2], axis=1)
    out.V[:, 2] = out.V[:, 2] * (0.26 - 0.16 * far) + lift * far**2 * np.sin(a * 2 + seed)
    out = paint(out.moved((0, 0, 0.16), size=size), colour, top=CREAM, low="#b5745a", sharp=85, patchy=0.1)
    out.C = mix(out.C, linear(CREAM), (far < 0.22) * 0.5)
    return out


def sand(m, parts, voxel, tris, rough=(2.5, 0.25), seed=0):
    skin = rough_(fused(parts, voxel, 2), rough[0], rough[1], seed)
    return m.add(skin, SAND, tris=tris, top=SAND_TOP, low=SAND_LOW, sharp=75, patchy=0.1, seed=seed)


def stone(m, parts, voxel, size, tris, seed=0, colour=STONE):
    skin, joint = stones(fine(fused(parts, voxel), voxel * 0.8), size, seed=seed)
    m.add(skin, colour, top=STONE_TOP, low=STONE_LOW, moss=MOSS_TOP, joint=joint, sharp=50, tris=tris, seed=seed, mossy=0.7)


# ---- the landmark


def CoralGate(m):
    """Two old corals that grew into each other: 125 wide, 120 high, one walks through along Y"""
    rng = np.random.default_rng(4)
    line = [(-50, -6, 13), (-56, 34, 12), (-43, 74, 10.5), (-16, 101, 9.5), (16, 105, 9.5), (42, 80, 10.5), (53, 38, 12), (46, -6, 14)]
    pts = [(x, math.sin(i * 1.7) * 6, z) for i, (x, z, r) in enumerate(line)]
    P = curve(pts, 26)
    R = np.interp(np.linspace(0, 7, 26), range(8), [l[2] for l in line])
    parts = [tube(P, R, 10)]
    tips = []

    def grow(p, way, long, r, depth):
        way = way / np.linalg.norm(way)
        tip = p + way * long
        mid = (p + tip) / 2 + rng.normal(size=3) * long * 0.1
        parts.append(tube(curve([p, mid, tip], 5), np.linspace(r, r * 0.72, 5), 7))
        if depth == 0:
            parts.append(ball(tip, r * 1.25, 2))
            tips.append(tip)
            return
        for k in (-1, 1):
            turn = rng.normal(size=3) * 0.35 + np.array((k * 0.45, 0.3 * rng.uniform(-1, 1), 0.2))
            grow(tip, way + turn, long * 0.72, r * 0.74, depth - 1)

    for at, way, long, r, depth in ((6, (-0.75, 0.2, 0.7), 24, 5.2, 2), (9, (-0.35, -0.3, 1), 26, 5, 2), (13, (0.1, 0.25, 1), 24, 4.6, 2), (16, (0.5, -0.2, 1), 22, 4.6, 1), (19, (0.8, 0.2, 0.7), 22, 5, 2), (3, (-1, -0.3, 0.45), 18, 4.4, 1), (23, (1, 0.35, 0.4), 17, 4.4, 1)):
        grow(P[at], np.array(way, float), long, r, depth)
    # Shelves that settled on it, and round heads at its feet
    for at, dx, dy, r in ((4, -10, 9, 15), (22, 12, -8, 14), (15, 4, 10, 11), (21, -9, -11, 11), (7, 9, -9, 10)):
        shelf = wobbly(lathe([(0, -3.5), (r * 0.35, -2.6), (r * 0.9, -0.4), (r, 0.9), (r * 0.9, 1.7), (r * 0.5, 1.1), (0, 0.8)], sides=12), 0.07, 5, at)
        parts.append(shelf.moved(P[at] + (dx, dy, 3), (rng.uniform(-9, 9), rng.uniform(-9, 9), 0)))
    for i in range(7):
        foot = P[0] if i % 2 == 0 else P[-1]
        a, r = i * 0.9 + 0.4, rng.uniform(6, 9.5)
        parts.append(ball((foot[0] + math.cos(a) * 21, math.sin(a) * 21, 1.5), (r, r, r * 0.8), 2))
    skin, joint = stones(fine(fused(parts, 2.1, 2), 1.7), 12, crack=0.1, bulge=0.07, seed=3)
    skin = rough_(skin, 5, 0.6, 2)
    side = np.clip((skin.V[:, 0] + 55) / 110, 0, 1)
    a = paint(skin, PINK, top="#f3c9b8", low="#b06a70", joint=joint, crack="#8a4a52", sharp=70, seed=1)
    b = paint(skin, PEACH, top="#f6dcae", low="#b8765a", joint=joint, crack="#8a5440", sharp=70, seed=1)
    a.C = mix(a.C, b.C, side + 0.25 * _noise(skin.V, 30, 3))
    high = np.clip((skin.V[:, 2] - 95) / 45, 0, 1) * (0.5 + 0.5 * _noise(skin.V, 14, 8))
    a.C = mix(a.C, linear(LILAC), high * 0.8)  # the young branches
    for tip in tips:
        near = np.linalg.norm(skin.V - tip, axis=1)
        a.C = mix(a.C, linear("#fbeede"), np.clip(1.5 - near / 7, 0, 1) * 0.85)
    m.add(a, tris=2150)
    # Polyps, small shells and a starfish that lives on it
    N, picks = a.normals(), rng.choice(len(a.V), 400, replace=False)
    bud = lathe([(0.9, -0.3), (1.2, 0.5), (0.75, 1.3), (0, 0.9)], sides=5)
    count = 0
    for k in picks:
        if count < 46 and 4 < a.V[k, 2] < 100 and N[k, 2] > -0.3:
            s = rng.uniform(1.1, 2.1)
            m.add(onto(bud.moved(size=s), a.V[k] - N[k] * 0.3, N[k]), ("#fbeede", "#f6d3a2", "#d9c6ea")[count % 3], low="#c98a80", sharp=80, patchy=0)
            count += 1
    for i, (x, y, z, s, t) in enumerate(((-34, 14, 0, 7, 20), (-66, -12, 0, 5, -50), (60, 15, 0, 6.5, 140), (30, -15, 0, 5, 200), (-52, 12, 27, 4, 0), (50, -11, 33, 4.5, 180))):
        shell = scallop(s, 5, 2, 4, colours=((CREAM, PINK), (LILAC, CREAM), (PEACH, CREAM))[i % 3])
        m.add(shell.moved((x, y, z + 0.4), (-55 if z == 0 else -20, 0, t)))
    m.add(whelk(8, (CREAM, PEACH), 7).moved((-22, -17, 2.4), (80, 0, 60)))
    m.add(star(5, "#d9785e", 1).moved((40, 18, 0.2)))
    m.add(star(3.6, LILAC, 2, 0.3).moved((-47, -14, 44), (0, 60, 150)))
    for i, (x, y, w) in enumerate(((-72, 10, 11), (-30, -12, 8), (70, -6, 12), (26, 14, 8), (-58, -22, 7), (58, 24, 7))):
        skin2, joint2 = stones(fine(rock((x, y, w * 0.22), (w * 1.3, w, w * 0.75), i + 3), 0.9), 4.5, seed=i)
        m.add(skin2, STONE, top=STONE_TOP, low=STONE_LOW, moss=MOSS_TOP, joint=joint2, sharp=50, tris=70, mossy=0.7)
    m.reach = 18
    m.shaded = 0.5
    m.tris = 3000


def StoneArch(m):
    """A gate of pale coral stone the sea washed out, grown over on top: 44 wide, 52 high"""
    P = curve([(-22, 0, -3), (-23, 1, 18), (-17, 0, 38), (-3, -1, 47), (11, 0, 45), (21, 1, 30), (23, 0, 12), (21, 0, -3)], 16)
    R = np.interp(np.linspace(0, 7, 16), range(8), [8.5, 7, 6.2, 5.6, 5.8, 6.3, 7.2, 8.8])
    span = tube(P, R, 8)
    span.V[:, 1] *= 1.25
    stone(m, [span, rock((-25, 3, 4), (16, 15, 12), 1), rock((26, -3, 3), (15, 14, 10), 2), rock((0, 0, 49), (22, 12, 7), 3)], 1.3, 8.5, 620, 5)
    for i, (x, y, z, r) in enumerate(((-6, 0, 53, (9, 6, 3.4)), (9, 1, 50, (6, 5, 2.8)))):
        m.add(crown((x, y, z), r, i + 2, 8), LEAF, tris=70, top=LEAF_TOP, low=LEAF_LOW, sharp=85)
    m.reach = 9
    m.tris = 760


# ---- coral families: pale, to be tinted; each about 10 high


def white(m, mesh, tris=None, **how):
    m.add(mesh, WHITE, tris=tris, top="#ffffff", low=WHITE_LOW, sharp=75, patchy=0.07, **how)


def CoralAntler(m):
    rng = np.random.default_rng(11)

    def grow(p, way, long, r, depth):
        way = way / np.linalg.norm(way)
        tip = p + way * long
        white(m, tube([p, (p + tip) / 2 + rng.normal(size=3) * long * 0.07, tip], [r, r * 0.88, r * 0.76], 5, False))
        if depth == 0:
            m.add(lathe([(r * 0.7, -r * 0.3), (r * 1.2, r * 0.5), (r * 0.8, r * 1.4), (0, r * 1.6)], tip, 5), "#ffffff", patchy=0, sharp=80)
            return
        for k in (-1, 1):
            turn = rng.normal(size=3) * 0.3 + np.array((k * 0.5 * math.cos(depth * 1.3), k * 0.5 * math.sin(depth * 1.3), 0.1))
            grow(tip, way + turn, long * 0.75, r * 0.76, depth - 1)

    grow(np.array((0.0, 0, -0.8)), np.array((0.08, 0, 1.0)), 4.2, 0.95, 2)
    grow(np.array((0.9, 0.5, -0.8)), np.array((0.7, 0.4, 0.8)), 2.6, 0.6, 1)
    white(m, rough_(ball((0, 0, 0), (1.9, 1.7, 0.9), 1), 1, 0.15))
    m.shaded = 0.4
    m.tris = 260


def CoralDome(m):
    """A brain coral with its folds, and a young one beside it"""
    for at, r, seed in (((0, 0, 2.6), (6, 5.6, 5), 1), ((5.6, 2.2, 1.0), (2.9, 2.7, 2.4), 2)):
        dome = ball((0, 0, 0), 1, 3)
        fold = np.sin(_noise(dome.V, 0.33, seed) * 22)
        dome.V *= (1 + 0.035 * fold)[:, None]
        dome = paint(dome.moved(at, size=r), WHITE, top="#ffffff", low=WHITE_LOW, sharp=85, patchy=0.05)
        dome.C *= (0.86 + 0.14 * np.clip(fold, -1, 1))[:, None]
        m.add(dome, tris=190 if seed == 1 else 70)
    m.shaded = 0.4
    m.tris = 260


def CoralTable(m):
    """Plates one above the other on a crooked stem"""
    white(m, tube(curve([(0, 0, -1), (0.5, 0.2, 3), (-0.3, 0, 6), (1.2, 0.5, 9.2)], 6), [1.3, 1.0, 0.85, 0.8, 0.7, 0.6], 6))
    for i, (x, y, z, r, tx, ty) in enumerate(((-0.2, 0, 6.2, 5.6, 5, -4), (1.6, 0.6, 9.4, 3.6, -7, 6), (-2.6, -1.6, 3.2, 2.4, 9, 12))):
        plate = wobbly(lathe([(0, -1.1), (r * 0.3, -0.8), (r * 0.88, -0.1), (r, 0.5), (r * 0.93, 0.75), (r * 0.5, 0.42), (0, 0.3)], sides=11), 0.08, 5, i)
        white(m, plate.moved((x, y, z), (tx, ty, i * 50)))
    m.shaded = 0.5
    m.tris = 240


def CoralPipes(m):
    """Organ pipes with open mouths"""
    rng = np.random.default_rng(5)
    for i in range(6):
        a, out = i * 1.26, 0.5 + 0.42 * i
        h, r = rng.uniform(5, 10.5) - i * 0.3, rng.uniform(0.85, 1.25)
        pipe = lathe([(r * 0.9, -1), (r * 0.8, h * 0.5), (r * 0.95, h - 0.5), (r * 1.25, h), (r * 0.8, h + 0.05), (r * 0.6, h - 1.1), (0, h - 1.3)], sides=6)
        pipe = paint(pipe, WHITE, top="#ffffff", low=WHITE_LOW, sharp=75, patchy=0.06)
        pipe.C[(pipe.V[:, 2] > h - 1.4) & (np.linalg.norm(pipe.V[:, :2], axis=1) < r * 0.7)] *= 0.5
        m.add(pipe.moved((math.cos(a) * out, math.sin(a) * out, 0), (math.sin(a) * -9, math.cos(a) * 9, i * 20)))
    white(m, rough_(ball((0, 0, -0.1), (3.3, 3.0, 0.9), 1), 1, 0.15))
    m.shaded = 0.4
    m.tris = 250


# ---- what golems and tiny people built


def tower(x, y, tall, seed=0):
    r = tall * 0.27
    t = lathe([(0, -1), (r * 1.25, -1), (r * 1.05, tall * 0.12), (r * 0.92, tall * 0.56), (r * 1.18, tall * 0.62), (r * 1.2, tall * 0.7), (r * 0.8, tall * 0.72), (r * 0.74, tall * 0.84), (r * 0.5, tall * 0.86), (r * 0.36, tall * 0.97), (0, tall)], sides=12)
    return bent(wobbly(t, 0.04, 5, seed), tall * 0.035 * math.sin(seed * 2), tall).moved((x, y, 0), (0, 0, seed * 40))


def SandCastle(m):
    """As a golem builds them, with a bucket: 30 high, the gate to the front. Shells for windows."""
    parts = [tower(0, -3.6, 30, 1), tower(-17.4, 12, 17, 2), tower(18, 10.8, 18.6, 3), tower(-15, -13, 13, 4), tower(15.5, -13.5, 12, 5)]
    parts.append(wobbly(lathe([(0, -2.5), (31, -2.5), (29, 0.2), (22, 1.4), (0, 2)], sides=16), 0.05, 6))
    for a, b in (((-17.4, 12), (18, 10.8)), ((-17.4, 12), (-15, -13)), ((18, 10.8), (15.5, -13.5)), ((-15, -13), (0, -3.6)), ((15.5, -13.5), (0, -3.6))):
        a, b = np.array(a), np.array(b)
        mid, way = (a + b) / 2, b - a
        turn = math.degrees(math.atan2(way[1], way[0]))
        parts.append(box((mid[0], mid[1], 3.6), (np.linalg.norm(way), 3.8, 8), 0.9, (0, 0, turn)))
        for k in range(-2, 3):  # merlons
            at = mid + way * k * 0.14
            parts.append(box((at[0], at[1], 8.2), (2.3, 3.6, 2.6), 0.5, (0, 0, turn)))
    skin = sand(m, parts, 0.8, 700, (2.2, 0.3), 2)
    # The gate, with a drawbridge of driftwood
    m.add(box((0.3, 12.2, 3.2), (5.4, 1.6, 6.4), 0.9), "#6b5236", low="#3a2a1c", sharp=60)
    m.add(box((0.3, 15.8, 0.9), (4.8, 7, 0.5), 0.1, (-8, 0, 3)), DRIFT, low="#8a7a64")
    for i, (x, y, z, s, t) in enumerate(((0, -3.6, 15, 3.4, 0), (-17.4, 12, 8.5, 2.6, 25), (18, 10.8, 9.5, 2.6, -25), (-4.5, -3.6, 9, 2.2, 45), (4.5, -3.6, 9.5, 2.2, -40), (-15, -13, 6.5, 2.0, 120), (15.5, -13.5, 6, 2.0, -120))):
        r = (30, 17, 18.6, 30, 30, 13, 12)[i] * 0.27 * 0.95
        a = math.radians(90 + t)
        shell = scallop(s, 5, 2, 3, colours=((PINK, CREAM), (CREAM, PEACH), (LILAC, CREAM))[i % 3]).moved((0, 0.3, -s * 0.45))
        m.add(shell.moved((x + math.cos(a) * r, y + math.sin(a) * r, z), (-6, 0, t)))
    m.add(whelk(3.2, (CREAM, PINK), 6).moved((0, -3.6, 29.2)))  # the spire
    m.add(tube([(18, 10.8, 18), (18.2, 10.8, 25.5)], 0.22, 4), WOOD)
    m.add(sheet([(18.2, 10.8, 25.3), (22.6, 11.6, 24.4), (18.2, 10.8, 22.6)], [(0, 1, 2)], 0.15), RED, top="#e58a72")
    m.add(star(2.6, "#d9785e", 3).moved((-9, 21, 1.7)))
    m.add(star(2, LILAC, 1).moved((11, 23, 1.2)))
    for i in range(7):  # a path of little shells to the gate
        m.add(ball((0.3 + 1.6 * math.sin(i * 1.4), 20 + i * 1.6, 1.3 - i * 0.2), (0.8, 0.8, 0.35), 1), (CREAM, PINK)[i % 2], patchy=0)
    m.reach = 7
    m.tris = 1150


def Pail(m):
    """A golem's beach bucket, 10 high, standing; water in it"""
    body = wobbly(lathe([(0, 0), (5.2, 0), (5.5, 0.6), (6.5, 9.2), (7.0, 9.4), (7.0, 10), (6.2, 10), (5.9, 9.0), (0, 8.8)], sides=12), 0.02, 3)
    body = paint(body, BLUE, top="#9cc3dc", low="#46708f", sharp=60)
    r = np.linalg.norm(body.V[:, :2], axis=1)
    body.C[(body.V[:, 2] > 9.1) & (r > 6.1)] = linear(GOLD)
    body.C[(body.V[:, 2] > 8.5) & (r < 6.0)] = linear("#8fd0d6")
    m.add(body)
    m.add(tube(curve([(-6.8, 0, 9.4), (-6.2, 2.5, 13.5), (0, 4, 15.6), (6.2, 2.5, 13.5), (6.8, 0, 9.4)], 8), 0.32, 4, False), "#d8d2c4")
    m.shaded = 0.4
    m.tris = 200


def Spade(m):
    """Stuck in the sand, 26 long"""
    blade = sheet([(-4.4, 0, 12), (4.4, 0, 12), (4.6, 0.8, 5), (2.6, 1.2, -1), (-2.6, 1.2, -1), (-4.6, 0.8, 5), (0, -0.7, 5), (0, -0.4, 12)], [(0, 7, 6, 5), (7, 1, 2, 6), (5, 6, 3, 4), (6, 2, 3)], 0.6)
    m.add(blade, RED, top="#e58a72", low="#8a3a32", sharp=40)
    m.add(tube([(0, -0.3, 11), (0.2, 0, 19), (0, 0.2, 25.5)], 0.85, 6), GOLD, low="#b08a3c")
    m.add(tube([(-3.6, 0.2, 25.5), (3.6, 0.2, 25.5)], 1.0, 6), RED)
    m.tris = 90


def Lighthouse(m):
    """Knee-high: 17 tall on its knoll, the keeper waves from the gallery"""
    stone(m, [ball((0, 0, -1.5), (10.5, 9.8, 4), 2), rock((1, -0.5, 1.2), (14, 13, 2.6), 3), rock((-8, 3, 0.4), (5, 4, 3.4), 4), rock((7.5, 5.5, 0.3), (4.4, 4, 3), 5), rock((6, -7, 0.2), (5, 4, 2.8), 6), rock((-6, -7, 0.3), (4, 4.4, 3.2), 7)], 0.6, 3.6, 330, 2, ROCK)
    tw = wobbly(lathe([(0, 1.5), (2.9, 1.5), (2.6, 2.6), (2.25, 6), (1.8, 10.2), (1.6, 12.4), (2.5, 12.7), (2.5, 13.1), (1.2, 13.2), (1.2, 13.25), (0, 13.25)], sides=11), 0.025, 4)
    tw = bent(tw, 0.5, 13)
    tw = paint(tw, CREAM, top="#fffaf0", low="#b9a78f", sharp=70, patchy=0.05)
    band = (np.floor((tw.V[:, 2] - 2.6) / 2.05) % 2 == 1) & (tw.V[:, 2] > 2.6) & (tw.V[:, 2] < 12.4)
    tw.C[band] = linear(RED) * (0.8 + 0.2 * np.clip(tw.normals()[band, 2] + 0.8, 0, 1))[:, None]
    tw.C[tw.V[:, 2] > 12.6] = linear("#5d564d")
    m.add(tw.moved((1.4, -1, 0)))
    top = np.array((1.9, -1, 13.2))
    for i in range(6):
        a = i * math.pi / 3
        m.add(tube([top + (math.cos(a) * 2.2, math.sin(a) * 2.2, -0.2), top + (math.cos(a) * 2.2, math.sin(a) * 2.2, 1.1)], 0.1, 3), CREAM)
        m.add(tube([top + (math.cos(a) * 1.05, math.sin(a) * 1.05, 0), top + (math.cos(a) * 1.0, math.sin(a) * 1.0, 2.3)], 0.09, 3), "#5d564d")
    m.glow(lathe([(0, 0), (0.95, 0.1), (0.95, 2.2), (0, 2.3)], top, 7), "#ffe2a0")
    roof = bent(wobbly(lathe([(0, -0.1), (1.7, -0.1), (2.1, -0.4), (1.4, 0.5), (0.6, 1.4), (0.15, 2.3), (0, 2.5)], sides=9), 0.05, 5), 0.5, 2.5)
    m.add(roof.moved(top + (0, 0, 2.4)), RED, top="#e58a72", low="#8d3a30", sharp=50)
    m.add(ball(top + (0.5, 0, 5.0), 0.3, 1), GOLD)
    for z in (5.4, 8.6):
        m.glow(box((1.4 + 0.5 * (z / 13) ** 2, 1.2 - z * 0.035, z), (0.6, 0.3, 0.95), 0.08), "#ffe2a0")
    # The keeper's cottage and the keeper
    home = box((0, 0, 1.2), (4, 3, 2.5), 0.3)
    m.add(home.moved((-4.4, 1, 2), (0, 0, -20)), CREAM, low="#a58c6c", sharp=40)
    roof = sheet([(-2.5, -1.9, 0), (2.5, -1.9, 0.1), (2.3, 0, 1.6), (-2.3, 0, 1.7), (-2.5, 1.9, 0.05), (2.5, 1.9, 0)], [(0, 1, 2, 3), (3, 2, 5, 4)], 0.3)
    m.add(roof.moved((-4.4, 1, 4.3), (0, 0, -20)), RED, top="#e58a72", low="#8d3a30", sharp=30)
    m.add(box((-3.2, 1.3, 5.6), (0.6, 0.6, 1.5), 0.1), "#9a8168")
    m.add(box((-3.4, 2.55, 2.9), (0.9, 0.15, 1.6), 0.05, (0, 0, -20)), "#6b4630")
    m.glow(box((-5.0, 2.0, 3.4), (0.8, 0.15, 0.8), 0.05, (0, 0, -20)), "#ffe2a0")
    k = top + (0, 1.75, 0)
    m.add(lathe([(0, 0), (0.3, 0.05), (0.26, 0.8), (0, 0.95)], k, 5), BLUE)
    m.add(ball(k + (0, 0, 1.2), 0.32, 1), "#f0d3b8", patchy=0)
    m.add(tube([k + (0.2, 0, 0.7), k + (0.8, 0, 1.6)], 0.09, 3), BLUE)
    m.add(lathe([(0.42, 0), (0.3, 0.12), (0.2, 0.35), (0, 0.4)], k + (0, 0, 1.42), 5), GOLD)
    for i in range(5):  # light stones up to the door
        m.add(ball((-2.4 + i * 0.5, 4.2 + i * 1.3, 1.7 - i * 0.42), (0.6, 0.5, 0.2), 1), STONE_TOP, patchy=0)
    m.reach = 4
    m.tris = 900


def ShellThrone(m):
    """About 60 studs: a great scallop for a back, a clam to sit on, whelks for arms. The seat is taken."""
    sand(m, [wobbly(lathe([(0, -2.7), (33, -2.7), (32, -0.6), (25, 0.4), (23.5, 2.6), (19, 3.4), (17.5, 5.6), (0, 6.2)], sides=18), 0.04, 5).moved((0, -3, 0))], 1.1, 240, (5, 0.4), 4)
    back = scallop(56, 9, 3, 6, thick=2.2, colours=(PINK, CREAM), deep=0.13)
    m.add(lighter(back, 420).moved((0, -15, 5), (6, 0, 0)))
    seat = wobbly(lathe([(0, 5), (11, 5), (12.8, 7.5), (14.6, 11.2), (14.8, 12.6), (13.2, 13.6), (11.6, 14.2), (9, 14.9), (0, 15.2)], sides=14), 0.035, 7)
    seat = paint(seat, "#d98a88", top=CREAM, low="#a8625f", sharp=60)
    seat.C[seat.V[:, 2] > 13.5] = linear(PINK)
    m.add(seat.moved((0, -4, 0)))
    for side in (-1, 1):
        m.add(whelk(27, (CREAM, "#d98a88"), 9).moved((side * 16.5, -9.5, 11), (-98, 0, side * 6)))
        m.add(wobbly(lathe([(0, 0), (5.2, 0), (4.6, 4.6), (4.9, 5.2), (0, 5.4)], sides=8), 0.04, 4).moved((side * 16.5, -3, 2.3)), LILAC, top="#ddd0ea", low="#84749a", sharp=60)
        m.add(wobbly(lathe([(0, -1), (3.8, -1), (2.9, 1), (2.5, 4.6), (3.3, 5.6), (0, 6.2)], sides=7), 0.05, 3).moved((side * 14, 19, 0)), CREAM, low="#b9a78f", sharp=60)
        m.add(ball((side * 14, 19, 9), 3.8, 2), "#f6f1fb", tris=80, top="#ffffff", low="#b9b0cc", sharp=88, patchy=0)
    # The crab, small, proud, crowned
    c, s = np.array((0, -3, 15.0)), 3.1
    shell = ball((0, 0, 0.95), (1.5, 1.2, 0.62), 2)
    shell.V[:, 1] *= 1 + 0.25 * np.cos(shell.V[:, 0] * 1.8)
    crab = [paint(shell, "#d2553f", top="#ef8a63", low="#f0c8a8", sharp=85)]
    for side in (-1, 1):
        for i in (-1, 0, 1):
            crab.append(paint(tube([(side * 1.0, i * -0.5, 0.9), (side * 1.9, i * -0.8, 1.25), (side * 2.3, i * -1.0, 0)], [0.17, 0.14, 0.07], 4), "#d2553f"))
        crab.append(paint(tube([(side * 1.1, 0.7, 1.1), (side * 2.0, 1.0, 2.0)], 0.2, 4), "#d2553f"))
        claw = ball((0, 0, 0), (0.5, 0.42, 0.85), 1)
        claw.V[:, 0] += 0.3 * np.clip(claw.V[:, 2], 0, 1) * np.sign(claw.V[:, 0] + 1e-9)
        crab.append(paint(claw.moved((side * 2.2, 1.05, 2.7), (0, side * 14, 0)), "#ef8a63", top="#f6b79a"))
        crab.append(paint(tube([(side * 0.42, 0.75, 1.4), (side * 0.46, 0.9, 2.3)], 0.09, 3), "#d2553f"))
        crab.append(paint(ball((side * 0.46, 0.92, 2.45), 0.32, 1), "#fbf8ff", patchy=0))
        crab.append(paint(ball((side * 0.46, 1.16, 2.48), 0.15, 1), "#2a2630", patchy=0))
    crown_ = lathe([(0.5, 0), (0.55, 0.45), (0.7, 0.9), (0.45, 0.5), (0, 0.5)], sides=6)
    crown_.V[::2, 2] *= 1.0
    crab.append(paint(crown_.moved((0, -0.15, 1.5)), GOLD, top="#f6dc8e", patchy=0, sharp=30))
    m.add(merged(*crab).moved(c, size=s))
    # Those who wait for an audience
    m.add(star(4, "#d9785e", 1).moved((-9, 26, 0.3)))
    m.add(star(3, LILAC, 2).moved((5, 29, 0.3), (0, 0, 30)))
    m.reach = 10
    m.tris = 1500


# ---- shells, starfish, plants, what the sea left


def Scallop(m):
    """A giant shell half in the sand, 10 high, hollow to the front; white enough to tint"""
    m.add(scallop(10, 7, 3, 5, colours=("#eed9cf", "#fffaf2")).moved((0, 0, -0.5), (-52, 0, 0)))
    m.add(rough_(ball((0, -1.5, -0.2), (5, 4, 0.9), 1), 2, 0.2), SAND, top=SAND_TOP, sharp=88)
    m.tris = 230


def Whelk(m):
    """Lying on its side, 10 long along X"""
    m.add(whelk(10, ("#fffaf2", "#e3c4b8"), 9).moved((-4.4, 0, 3.1), (0, 82, 0)))
    m.add(rough_(ball((0, 0, -0.2), (5.5, 4, 0.9), 1), 2, 0.2), SAND, top=SAND_TOP, sharp=88)
    m.tris = 230


def Starfish(m):
    """1 stud from heart to tip, pale: tint it"""
    m.add(star(1, "#f3ddd0", 0.6, 0.06))
    m.shaded = 0.35
    m.tris = 110


def SeaLily(m):
    """A round leaf on the water, 5 across, and a pale bloom whose heart glows"""
    pad = wobbly(lathe([(0, -0.05), (4.7, -0.1), (5, 0.12), (4.6, 0.28), (0, 0.2)], sides=14), 0.03, 6)
    notch = np.abs(np.arctan2(pad.V[:, 1], pad.V[:, 0]) - 2.4) < 0.24
    pad.V[notch, :2] *= 0.35
    m.add(pad, "#5f9d70", top="#8fc08a", low="#3f7a62", sharp=60)
    for ring, (n, r, lift, c) in enumerate(((7, 2.3, 0.5, "#f1cfd8"), (5, 1.5, 1.1, "#fbeef2"))):
        for i in range(n):
            a = i * 2 * math.pi / n + ring * 0.5
            way = np.array((math.cos(a), math.sin(a), 0))
            petal = sheet([(0, 0, 0), (r * 0.55, -r * 0.3, lift * 0.6), (r, 0, lift + 0.5), (r * 0.55, r * 0.3, lift * 0.6)], [(0, 1, 2, 3)], 0.08)
            m.add(petal.moved((1.2, 0.8, 0.3), (0, 0, math.degrees(a))), c, top="#ffffff", sharp=60, patchy=0)
    m.glow(ball((1.2, 0.8, 1.1), 0.55, 1), "#ffe9a0")
    m.shaded = 0.3
    m.tris = 150


def Seagrass(m):
    """Blades that sway, 10 high, from a dark bed"""
    rng = np.random.default_rng(8)
    for i in range(7):
        a, r = i * 2.4, 0.4 + 0.42 * i
        h, ph = rng.uniform(6, 10.5), rng.uniform(0, 6)
        way = np.array((math.cos(a + 1.5), math.sin(a + 1.5), 0))
        P = np.array([np.array((r * math.cos(a), r * math.sin(a), -0.5)) + (0, 0, h * t) + way * 0.9 * math.sin(ph + t * 5) * t**0.5 for t in np.linspace(0, 1, 5)])
        side = np.cross(way, (0, 0, 1))
        W = np.array([0.35, 0.6, 0.62, 0.45, 0.04])[:, None] * side
        V = np.r_[P - W, P + W + way * 0.12]
        T = [t for k in range(4) for t in ((k, k + 5, k + 6), (k, k + 6, k + 1), (k, k + 6, k + 5), (k, k + 1, k + 6))]
        m.add(Mesh(V, T), "#4b8f6c", top="#9bcf86", low="#1f5a4c", sharp=40)
    m.add(rough_(ball((0, 0, -0.3), (4.4, 4, 0.8), 1), 2, 0.2), "#3c7a66", top="#5f9d70", sharp=88)
    m.shaded = 0.25
    m.tris = 200


def Driftwood(m):
    """A bleached trunk with stumps of branches, 20 long along X"""
    trunk = tube(curve([(-10, 0, 1.1), (-4, 0.6, 1.5), (3, -0.3, 1.9), (10, 0.5, 3.0)], 7), [1.7, 1.45, 1.3, 1.2, 1.05, 0.9, 0.7], 6)
    m.add(rough_(trunk, 1.5, 0.12), DRIFT, top="#e6dccb", low="#8f8270", sharp=60)
    for p, tip, r in (((3, 0, 2), (6, 3, 6.5), 0.7), ((-3.5, 0.3, 1.6), (-6, -3.5, 4.2), 0.6), ((7.5, 0.2, 2.6), (9.5, -2, 5.6), 0.4)):
        m.add(tube([p, tip], [r, r * 0.5], 4), "#d8ccb8", low="#8f8270")
    m.add(lathe([(0, 0), (2.2, 0.3), (1.9, 0.5), (0, 0.6)], (-10.2, 0, 1.1), 6, (0, -86, 0)), "#b3a48c")
    m.shaded = 0.45
    m.tris = 150


def Sandbar(m):
    """Sand the tide heaped up: 34 across, its top at 0, and 9 deep"""
    bar = wobbly(lathe([(0, -9), (19, -9), (17, -1.6), (14.5, -0.3), (9, 0.35), (0, 0.6)], sides=14), 0.08, 3)
    bar.V[:, 0] *= 1.25
    ripple = np.sin(bar.V[:, 0] * 0.9 + 2 * np.sin(bar.V[:, 1] * 0.3)) * (bar.V[:, 2] > -0.5)
    bar.V[:, 2] += 0.12 * ripple
    bar = paint(bar, SAND, top=SAND_TOP, low=SAND_LOW, sharp=85)
    bar.C *= (0.95 + 0.05 * ripple)[:, None]
    m.add(bar)
    m.shaded = 0.2
    m.tris = 160


# ---- toys of the tiny people


def Ship(m):
    """One of their ships, 24 from stem to stern, on its keel, the bow to the front"""
    hull = ball((0, 0, 0), (4.4, 12, 5), 2)
    hull.V[:, 2] = np.minimum(hull.V[:, 2], 1.6 + 1.3 * (hull.V[:, 1] / 12) ** 2)
    hull.V[:, 0] *= 1 - 0.45 * np.clip(hull.V[:, 1] / 12, 0, 1) ** 2
    hull = paint(hull.moved((0, 0, 4.4)), "#8a5f3c", low="#4c3324", top="#c79d68", sharp=60)
    hull.C[(hull.V[:, 2] > 4.6) & (hull.V[:, 2] < 5.6)] = linear(RED)
    m.add(hull, tris=140)
    m.add(box((0, -6.5, 7.6), (6, 6.4, 3.2), 0.5), CREAM, low="#b9a78f", sharp=40)
    m.add(sheet([(-3.6, -10.2, 0), (3.6, -10.2, 0), (3.6, -2.9, 0), (-3.6, -2.9, 0), (0, -10.2, 0.9), (0, -2.9, 0.9)], [(0, 4, 5, 3), (4, 1, 2, 5)], 0.3).moved((0, 0, 9.2)), RED, top="#e58a72")
    m.add(tube([(0, 1.5, 5), (0.3, 1.5, 15), (0, 1.8, 26)], [0.6, 0.5, 0.35], 5), WOOD, low=WOOD_LOW)
    m.add(tube([(-6, 1.6, 21.5), (6, 1.6, 21.8)], 0.3, 4), WOOD)
    sail = sheet([(-5.8, 0, 12), (0, 1.6, 10.6), (5.8, 0, 12), (5.6, 0, 9.8), (0, 2.4, 4.6), (-5.6, 0, 9.8), (5.2, 0, 0.6), (0, 1.8, 0), (-5.2, 0, 0.6)], [(0, 5, 4, 1), (1, 4, 3, 2), (5, 8, 7, 4), (4, 7, 6, 3)], 0.14)
    m.add(sail.moved((0, 1.9, 9.8)), "#f4efe2", low="#d8cdb6", sharp=70)
    m.add(sheet([(0, 1.8, 26), (0.4, -2.4, 25.4), (0, 1.8, 24.4)], [(0, 1, 2)], 0.12), GOLD)
    m.shaded = 0.45
    m.tris = 330


def Rod(m):
    """A giant's fishing rod on its forked sticks: the butt 12 behind, the tip 46 ahead and 44 up"""
    butt, tip = np.array((0, -12, 1.0)), np.array((0.0, 46, 44))
    P = curve([butt, butt + (tip - butt) * 0.34 + (0, 0, 1.5), butt + (tip - butt) * 0.7 + (0, 0, 1.2), tip], 8)
    m.add(tube(P, np.linspace(1.7, 0.6, 8), 6), "#b08a5c", top="#d8b98a", low=WOOD_LOW, sharp=60)
    rest = butt + (tip - butt) * 0.34 + (0, 0, 1.2)
    for side in (-1, 1):
        m.add(tube(curve([(side * 5.5, 8, -2), (side * 1.5, rest[1] - 0.3, rest[2] - 6), rest + (side * -3.2, 0.4, 5)], 5), [1.4, 1.25, 1.1, 0.95, 0.7], 5), BARK, top="#93704a", low=BARK_LOW, sharp=60)
    reel = butt + (tip - butt) * 0.16
    m.add(lathe([(0, -2.6), (3.6, -2.6), (3.7, -1.8), (2.2, -1.5), (2.2, 1.5), (3.7, 1.8), (3.6, 2.6), (0, 2.6)], reel + (0, 0, -3.2), 9, (0, 90, 0)), GOLD, top="#f2d68e", low="#8f7030", sharp=40)
    m.add(tube([reel + (3.2, 0, -3.2), reel + (4.6, 0, -3.2), reel + (4.6, 1.8, -1.6)], 0.4, 4), "#5d564d")
    for t in (0.5, 0.75, 0.98):  # rings for the line
        p = butt + (tip - butt) * t + (0, 0, 1.8 - t)
        m.add(lathe([(0.9, -0.2), (1.2, 0), (0.9, 0.2)], p + (0, 0, 1.1), 5, (50, 0, 0)), "#5d564d")
    m.reach = 5
    m.tris = 330


def Float(m):
    """A round float, 2 across, the water line at 0; pale, to be tinted. Also a lamp on a buoy."""
    f = wobbly(lathe([(0, -1.0), (0.6, -0.85), (1.0, -0.1), (0.95, 0.4), (0.6, 0.85), (0.22, 1.05), (0.2, 1.4), (0, 1.45)], sides=9), 0.03, 3)
    f = paint(f, "#f2ede4", top="#ffffff", low="#a79f94", sharp=80, patchy=0.04)
    f.C[np.abs(f.V[:, 2] - 0.15) < 0.2] *= 0.72
    m.add(f)
    m.shaded = 0.3
    m.tris = 110


def Clam(m):
    """A shell big enough to sleep in, 19 across, the hinge at the back; its flesh is a cushion"""
    bowl = wobbly(lathe([(0, -1), (6.5, -0.8), (9.2, 1.2), (9.9, 3.4), (9.5, 4.3), (8.2, 4.5), (0, 4.9)], sides=14), 0.045, 7)
    bowl = paint(bowl, "#d9cfc4", top="#f3ebe0", low="#8f8072", sharp=60)
    a = np.arctan2(bowl.V[:, 1], bowl.V[:, 0])
    bowl.C *= (0.86 + 0.14 * np.cos(a * 7))[:, None]
    bowl.C[(bowl.V[:, 2] > 4.4) & (np.linalg.norm(bowl.V[:, :2], axis=1) < 8.5)] = linear("#f4e3d6")
    m.add(bowl)
    m.add(ball((0, -9, 5.8), (3.4, 2.6, 2.6), 1), "#b9aa9c", low="#8f8072", sharp=85)  # the hinge
    m.tris = 180


def ClamLid(m):
    """The lid of the clam: its hinge at 0, 0, 0, it reaches 19 to the front"""
    lid = wobbly(lathe([(9.9, 0), (9.6, 1.3), (7.6, 2.6), (4, 3.4), (0, 3.6), (0, 3.0), (4, 2.7), (7.4, 1.9), (9.0, 0.6), (9.9, 0)], sides=14), 0.045, 7)
    lid = paint(lid, "#eee6dc", top="#ffffff", low="#b3a296", sharp=60)
    a = np.arctan2(lid.V[:, 1], lid.V[:, 0])
    lid.C *= (0.84 + 0.16 * np.cos(a * 7))[:, None]
    m.add(lid.moved((0, 9.5, 0)))
    m.shaded = 0.4
    m.tris = 160


def NetPost(m):
    """A post in the water with a striped ball on top: the water at 0, the ball at 9, the foot 22 down"""
    m.add(tube(curve([(0.6, 0, -22), (0, 0.3, -8), (0.2, 0, 2), (0, 0, 8.2)], 5), [1.5, 1.35, 1.25, 1.15, 1.05], 6), WOOD, top="#b99668", low=WOOD_LOW, sharp=60)
    top = paint(ball((0, 0, 9.4), 2.3, 2), "#f4efe6", top="#ffffff", low="#b9b0a4", sharp=85, patchy=0.03)
    top.C[np.sin(np.arctan2(top.V[:, 1], top.V[:, 0]) * 3 + top.V[:, 2] * 0.9) > 0.1] *= linear("#d9897c") / linear("#f4efe6")
    m.add(top, tris=70)
    m.add(tube(curve([(1.3, 0, 3.2), (0, 1.3, 3.0), (-1.3, 0, 2.8), (0, -1.3, 3.0), (1.3, 0, 3.2)], 7), 0.28, 3, False), "#d8c8a0")
    m.tris = 130


def Net(m):
    """A net between two posts: 13 long along X, hangs from 0 down to -9"""
    P, F, n = [], [], 7
    for i in range(n):
        t = i / (n - 1)
        sag = 1.6 * math.sin(t * math.pi)
        P += [((t - 0.5) * 13, 0.5 * math.sin(t * 9), -sag), ((t - 0.5) * 13, 0.9 * math.sin(t * 7 + 1), -4.5 - sag * 0.4), ((t - 0.5) * 13, 0.4 * math.sin(t * 8 + 2), -9 + 0.5 * sag)]
    for i in range(n - 1):
        k = i * 3
        F += [(k, k + 3, k + 4, k + 1), (k + 1, k + 4, k + 5, k + 2)]
    net = paint(sheet(P, F, 0.1), "#e9dfc8", sharp=80, patchy=0)
    net.C[::2] *= 0.62  # knots
    m.add(net)
    m.shaded = 0.15
    m.tris = 110
