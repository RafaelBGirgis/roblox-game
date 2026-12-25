# set: WorldShallows
"""The Coral Shallows: the coral gate, coral families to be tinted, sandcastles, shells, the lighthouse, toys of the tiny people."""
from model import *

ROUGH = "StoneArch SandCastle Sandbar".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise

SAND, SAND_TOP, SAND_LOW = "#f3d59a", "#fff0c8", "#d9a765"
STONE, STONE_TOP, STONE_LOW = "#dcccb8", "#f6ead6", "#b09a80"  # pale coral stone
PINK, PEACH, LILAC, CREAM, TEAL = "#ff8a94", "#ffae5c", "#b48cf2", "#fff2dc", "#3fcfc4"
WHITE, WHITE_LOW = "#fffaf5", "#e9ddd6"  # what is tinted in the world
WOOD, WOOD_LOW, DRIFT = "#b98552", "#7a5234", "#dccdb2"
RED, BLUE, GOLD = "#f0604e", "#46a8e8", "#ffcf55"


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


def fan(size, colours=(PINK, CREAM), ribs=4):
    """The light one, 8 to 12 triangles: a fan shell flat against a wall, looking to +Y"""
    n = ribs * 2 + 1
    V, C = [(0, size * 0.1, 0)], [linear(colours[0])]
    for i in range(n):
        a = -1.2 + 2.4 * i / (n - 1)
        r = size * (1.0 if i % 2 else 0.86) * (1 - 0.12 * (a / 1.2) ** 2)
        V.append((r * math.sin(a), size * (0.3 if i % 2 else 0.12), r * math.cos(a)))
        C.append(linear(colours[1 if i % 2 else 0]))
    return Mesh(V, [(0, i + 1, i + 2) for i in range(n - 1)], np.array(C), np.full(n + 1, 20.0))


def whelk(size, colours=(CREAM, PINK), sides=8):
    """A cone of whorls, its mouth end at 0 and its point `size` up along Z"""
    prof, z, r = [(0, 0)], 0.0, size * 0.36
    for k in range(4):
        h = size * 0.33 * 0.76**k
        prof += [(r * 0.8, z + h * 0.06), (r * 1.04, z + h * 0.55)]
        z, r = z + h, r * 0.7
    prof.append((0, z + size * 0.1))
    out = lathe(prof, sides=sides)
    ring = (np.arange(len(out.V)) - 1) // sides
    out = paint(out, colours[0], sharp=80, patchy=0.05)
    out.C[(ring % 2 == 0) & (np.arange(len(out.V)) > 0)] = linear(colours[1])
    a = np.arctan2(out.V[:, 1], out.V[:, 0])  # the whorls climb
    out.V[:, 2] += (a / math.pi) * size * 0.05 * (1 - out.V[:, 2] / size)
    lip = paint(lathe([(0, 0), (size * 0.2, 0.02), (size * 0.24, size * 0.1), (0, size * 0.06)], sides=7).moved((size * 0.2, 0, size * 0.03), (0, 70, 0)), "#ff9c94", patchy=0)
    return merged(out, lip)


def star(size, colour=PEACH, seed=0, lift=0.0):
    """Five fat arms, lying flat"""
    out = ball((0, 0, 0), 1, 2)
    a = np.arctan2(out.V[:, 1], out.V[:, 0])
    arm = np.abs(np.cos(2.5 * a + seed)) ** 2.2
    out.V[:, :2] *= (0.3 + 0.75 * arm)[:, None]
    far = np.linalg.norm(out.V[:, :2], axis=1)
    out.V[:, 2] = out.V[:, 2] * (0.26 - 0.16 * far) + lift * far**2 * np.sin(a * 2 + seed)
    out = paint(out.moved((0, 0, 0.16), size=size), colour, top=CREAM, low="#e08058", sharp=85, patchy=0.1)
    out.C = mix(out.C, linear(CREAM), (far < 0.22) * 0.5)
    return out


def sand(m, parts, voxel, tris, rough=(2.5, 0.25), seed=0):
    skin = rough_(fused(parts, voxel, 2), rough[0], rough[1], seed)
    return m.add(skin, SAND, tris=tris, top=SAND_TOP, low=SAND_LOW, sharp=75, patchy=0.1, seed=seed)


def stone(m, parts, voxel, size, tris, seed=0, colour=STONE, mossy=0.7, low=STONE_LOW):
    skin, joint = stones(fine(fused(parts, voxel), voxel * 0.8), size, crack=0.24, bulge=0.13, seed=seed)
    m.add(skin, colour, top=STONE_TOP, low=low, moss=MOSS_TOP, joint=joint, crack="#a8876a", sharp=45, tris=tris, seed=seed, mossy=mossy)


# ---- the landmark


def ridged(P, R, ridges, deep, knobs, twist, flare=0.0, seed=0):
    """A grown trunk along P: ridges that wind round it, knobbled in turn like rows of polyps; flare: the ridges
    spread into roots at both ends. Returns the mesh and how high each corner stands on its ridge (0 or 1)"""
    n, sides = len(P), ridges * 2
    out = tube(P, 1.0, sides, False)
    ring, side = np.arange(len(out.V)) // sides, np.arange(len(out.V)) % sides
    high = side % 2 == 0
    end = np.clip(1 - np.minimum(ring, n - 1 - ring) / 2.0, 0, 1)
    wide = R[ring] * np.where(high, 1 + knobs * np.where((ring + side // 2) % 2 == 0, 1, -0.35), 1 - deep)
    wide = wide * (1 + 0.1 * np.sin(side // 2 * 2.4 + seed + ring * 0.9)) * (1 + flare * end * np.where(high, 1 + 0.5 * np.sin(side * 1.9 + seed), 0.35))
    middle, turn = P[ring], twist * ring
    way = np.gradient(P, axis=0)
    way = (way / np.linalg.norm(way, axis=1)[:, None])[ring]
    arm = out.V - middle
    arm = arm * np.cos(turn)[:, None] + np.cross(way, arm) * np.sin(turn)[:, None]
    out.V = middle + arm * wide[:, None]
    return out, high.astype(float)


def CoralGate(m):
    """Two old corals that grew into each other: 125 wide, 120 high, one walks through along Y"""
    rng = np.random.default_rng(4)
    line = [(-50, -6, 15), (-57, 30, 12.5), (-45, 72, 11), (-16, 99, 10), (16, 103, 10), (43, 78, 11), (54, 36, 12.5), (46, -6, 16)]
    P = curve([(x, math.sin(i * 1.7) * 6, z) for i, (x, z, r) in enumerate(line)], 26)
    R = np.interp(np.linspace(0, 7, 26), range(8), [l[2] for l in line])
    # Two trunks that wind round each other, both ribbed and knobbled
    long = 20
    Q, S = curve([(x, math.sin(i * 1.7) * 6, z) for i, (x, z, r) in enumerate(line)], long), np.interp(np.linspace(0, 25, long), range(26), R)
    first, high_a = ridged(Q, S * 0.98, 6, 0.2, 0.24, 0.08, 0.36, 1)
    turns = np.linspace(0, 5.2 * math.pi, long)
    around = Q + np.stack([np.cos(turns), np.sin(turns), 0 * turns], -1) * (S * 0.78)[:, None]
    second, high_b = ridged(around, S * 0.56, 4, 0.2, 0.3, -0.12, 0.36, 4)
    trunk, crest = merged(first, second), np.r_[high_a, high_b]
    skin = fused([tube(P, R, 10), tube(around, S * 0.54, 7)], 2.0, 1)  # only to find places on it

    def tone(V):
        """From coral pink on the left to orange on the right"""
        side = np.clip((V[:, 0] + 48) / 96 + 0.2 * _noise(V, 26, 3), 0, 1)
        return mix(np.tile(linear(PINK), (len(V), 1)), linear("#ff9a48"), side)

    N = skin.normals()
    tree = BVHTree.FromPolygons(trunk.V.tolist(), trunk.T.tolist())
    skin.V = np.array([tree.find_nearest(Vector(v))[0] for v in skin.V])  # what settles there touches the trunk
    a = paint(trunk, PINK, sharp=75, patchy=0.1)
    up, high = trunk.normals()[:, 2], np.clip(trunk.V[:, 2] / 110, 0, 1)
    a.C = tone(trunk.V)
    a.C = mix(a.C, linear("#e0486e"), (1 - high) ** 2 * 0.4)
    out = np.linalg.norm(trunk.V - np.r_[np.repeat(Q, 12, 0), np.repeat(around, 8, 0)], axis=1) / np.r_[np.repeat(S, 12), np.repeat(S * 0.56, 8)]
    a.C = mix(a.C, linear("#ffecd4"), np.clip(out - 0.9, 0, 0.4) * 1.5 + 0.3 * np.clip(up, 0, 1))  # pale knobs
    a.C = mix(a.C, linear("#f0506e"), (1 - crest) * 0.45)
    m.add(a)

    def grow(p, way, long, r, depth, share):
        way = way / np.linalg.norm(way)
        tip = p + way * long
        limb = tube([p - way * r * 0.5, (p + tip) / 2 + rng.normal(size=3) * long * 0.05, tip + way * r * 0.2], [r * 1.15, r * 0.9, r * 0.82], 5, False)
        limb = paint(limb, PINK, sharp=80, patchy=0)
        t = np.clip(share + 0.3 * (limb.V - p) @ way / long, 0, 1)
        limb.C = mix(tone(limb.V), linear(LILAC), t)
        m.add(limb)
        if depth == 0:
            knob = lathe([(r * 0.8, -r * 0.4), (r * 1.55, r * 0.9), (0, r * 2.15)], sides=6)
            m.add(onto(knob, tip, way), "#fff0da", top="#ffffff", low="#f2c2f0", sharp=88, patchy=0)
            return
        for k in (-1, 0, 1) if depth == 2 and at_ == 12 else (-1, 1):
            turn = rng.normal(size=3) * 0.22 + np.array((k * 0.75, 0.5 * (1 if (k + depth) % 2 else -1), 0.15))
            grow(tip, way + turn, long * 0.72, r * 0.72, depth - 1, share + 0.35)

    for at_, way, long, r, depth in ((6, (-0.8, 0.2, 0.6), 20, 6, 1), (8, (-0.6, -0.2, 0.9), 22, 6.4, 2), (12, (-0.05, 0.25, 1), 21, 6, 2), (16, (0.45, -0.2, 1), 22, 6.2, 2), (19, (0.9, 0.2, 0.6), 20, 6, 1), (22, (1, 0.35, 0.4), 16, 5.4, 1)):
        grow(P[at_], np.array(way, float), long, r, depth, 0.1)
    # Shelves that settled on it, each its own colour
    for k, (at, dx, dy, r) in enumerate(((4, -9, 10, 17), (21, 11, -9, 17), (16, 3, 12, 13), (22, -8, -12, 12))):
        colour = (TEAL, GOLD, TEAL, LILAC, GOLD, LILAC)[k]
        shelf = wobbly(lathe([(0, -r * 0.42), (r * 0.9, -0.6), (r, 1.2), (r * 0.6, 1.5), (0, 0.6)], sides=11), 0.08, 5, at)
        shelf = paint(shelf, colour, top="#fff6e0", low=colour, sharp=60, patchy=0.05)
        shelf.C = mix(np.tile(linear(colour), (len(shelf.V), 1)), linear("#fffbe8"), (np.linalg.norm(shelf.V[:, :2], axis=1) > r * 0.8) * 0.55)
        m.add(shelf.moved(P[at] + (dx, dy, 3), (rng.uniform(-8, 8), rng.uniform(-8, 8), 0)))
    # Polyps in little crowds, small shells and a starfish that lives on it
    bud = lathe([(0.8, -0.5), (1.35, 1.0), (0, 0.45)], sides=5)  # an open cup

    def spots(low, high, steep, count):
        """Places on the skin, far from each other: one after the other the farthest from those before"""
        some = rng.permutation(np.flatnonzero((skin.V[:, 2] > low) & (skin.V[:, 2] < high) & (N[:, 2] > steep) & (N[:, 2] < 0.6)))[:500]
        picked = [some[0]]
        while len(picked) < count:
            gap = np.min([np.linalg.norm(skin.V[some] - skin.V[k], axis=1) for k in picked], axis=0)
            picked.append(some[np.argmax(gap)])
        return picked

    for c, k in enumerate(spots(20, 104, -0.3, 11)):
        near = np.argsort(np.linalg.norm(skin.V - skin.V[k], axis=1))[:150]
        for j in range(3):
            at = near[(j * 41) % 150]
            cup = paint(bud.moved(size=rng.uniform(3.0, 4.8)), ("#fff4e0", GOLD, TEAL)[c % 3], sharp=40, patchy=0)
            cup.C[-1] = linear(("#ff8a94", "#e8743c", "#1f8f98")[c % 3])
            m.add(onto(cup, skin.V[at] + N[at] * 0.6, N[at]))
    for i, k in enumerate(spots(17, 60, -0.3, 9)):
        shell = fan(rng.uniform(6, 9), ((TEAL, CREAM), (LILAC, CREAM), (GOLD, CREAM))[i % 3], 4)
        yaw = math.degrees(math.atan2(N[k, 1], N[k, 0])) - 90
        m.add(shell.moved((0, 0, 0), (0, rng.uniform(-25, 25), 0)).moved(skin.V[k] + N[k] * 0.4, (0, 0, yaw)))
    k = spots(30, 60, -0.2, 3)[-1]
    m.add(onto(star(7, "#ff5f48", 1), skin.V[k] - N[k] * 0.6, N[k]))
    m.reach = 14
    m.shaded = 0.3
    m.tris = 4000


def StoneArch(m):
    """A gate of pale coral stone the sea washed out, grown over on top: 44 wide, 52 high"""
    P = curve([(-22, 0, -3), (-23, 1, 18), (-17, 0, 38), (-3, -1, 47), (11, 0, 45), (21, 1, 30), (23, 0, 12), (21, 0, -3)], 16)
    R = np.interp(np.linspace(0, 7, 16), range(8), [9.5, 7.4, 6.6, 6, 6.2, 6.8, 7.6, 9.8])
    span = tube(P, R, 8)
    span.V[:, 1] *= 1.25
    stone(m, [span, rock((-25, 3, 4), (17, 16, 14), 1), rock((26, -3, 3), (16, 15, 12), 2), rock((0, 0, 50), (24, 14, 8), 3)], 1.2, 11, 310, 5, "#ffdcc0", 0.72, "#e8a98c")
    for i, (x, y, z, r, c) in enumerate(((-27, 10, 6, 6, PINK), (28, 7, 5, 6.5, "#ff9a48"), (14, -8, 40, 4, LILAC))):  # what settled on it
        for k in range(3):
            a = k * 2.1 + i
            tip = np.array((x + math.cos(a) * r * 0.7, y + math.sin(a) * r * 0.5, z + r))
            m.add(tube([(x, y, z - 4), tip], [r * 0.3, r * 0.2], 5, False), c, top="#fff0da", sharp=80, patchy=0)
            m.add(lathe([(r * 0.2, -0.3), (r * 0.3, r * 0.2), (0, r * 0.45)], tip, 5), "#fff4e0", sharp=88, patchy=0)
    m.reach = 9
    m.tris = 900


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
    m.tris = 200


def CoralDome(m):
    """A brain coral with its folds, and a young one beside it"""
    for at, r, sides in (((0, 0, 0), (6, 5.6, 7.4), 22), ((5.8, 2.4, 0), (2.9, 2.7, 3.4), 12)):
        rows = [(0.86, -0.12), (1.0, 0.22), (0.86, 0.6), (0.5, 0.88)] if sides > 12 else [(0.9, -0.1), (0.95, 0.35), (0.55, 0.85)]
        dome = lathe(rows + [(0, 0.98)], sides=sides)
        ring = np.arange(len(dome.V) - 1)
        groove = np.r_[(ring % sides) % 2 == 1, False]
        a = dome.V[:, 2] * 1.1 + 0.25 * np.sin(dome.V[:, 2] * 7)
        x, y = dome.V[:, 0].copy(), dome.V[:, 1].copy()
        dome.V[:, 0], dome.V[:, 1] = x * np.cos(a) - y * np.sin(a), x * np.sin(a) + y * np.cos(a)
        dome.V[groove] *= (0.88, 0.88, 0.95)
        dome = paint(dome.moved(at, size=r), WHITE, top="#ffffff", low=WHITE_LOW, sharp=30, patchy=0.03)
        dome.C[groove] *= 0.72
        m.add(dome)
    m.shaded = 0.3
    m.tris = 300


def CoralTable(m):
    """Plates one above the other on a crooked stem"""
    white(m, tube(curve([(0, 0, -1), (0.5, 0.2, 3), (-0.3, 0, 6), (1.2, 0.5, 9.2)], 5), [1.5, 1.1, 0.9, 0.8, 0.6], 5, False))
    for i, (x, y, z, r, tx, ty) in enumerate(((-0.4, 0, 6.0, 5.4, 6, -5), (1.6, 0.6, 9.0, 3.5, -8, 7), (-2.8, -1.6, 3.2, 2.7, 9, 12))):
        plate = wobbly(lathe([(0, -r * 0.34), (r * 0.94, -0.25), (r, 0.35), (r * 0.62, 0.42), (0, 0.0)], sides=12 if i < 2 else 9), 0.07, 5, i)
        plate = paint(plate, WHITE, top="#ffffff", low=WHITE_LOW, sharp=50, patchy=0.04)
        far = np.linalg.norm(plate.V[:, :2], axis=1) / r
        plate.C *= np.where(far > 0.85, 1.0, np.where(far > 0.5, 0.82, 0.62))[:, None]  # a pale rim
        m.add(plate.moved((x, y, z), (tx, ty, i * 50)))
    m.shaded = 0.4
    m.tris = 215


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
    m.tris = 215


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
    skin = sand(m, parts, 0.7, 330, (2.2, 0.25), 2)
    # The gate, with a drawbridge of driftwood
    m.add(box((0.3, 12.2, 3.2), (5.4, 1.6, 6.4), 0), "#6b5236", low="#3a2a1c", sharp=60)
    m.add(box((0.3, 15.8, 0.9), (4.8, 7, 0.5), 0, (-8, 0, 3)), DRIFT, low="#8a7a64")
    for i, (x, y, z, s, t) in enumerate(((0, -3.6, 13.5, 5, 0), (-17.4, 12, 7.2, 3.4, 25), (18, 10.8, 8, 3.6, -25), (0, -3.6, 9, 3.6, 62), (0, -3.6, 9.5, 3.6, -62), (0, -3.6, 12, 4.4, 180), (-15, -13, 5, 3, 120), (15.5, -13.5, 5, 3, -120), (-17.4, 12, 6, 3, 115), (18, 10.8, 6.6, 3, -115))):
        r = (30, 17, 18.6, 30, 30, 30, 13, 12, 17, 18.6)[i] * 0.27 * 0.96
        a = math.radians(90 + t)
        shell = fan(s, ((PINK, CREAM), (TEAL, CREAM), (LILAC, CREAM))[i % 3])
        m.add(shell.moved((x + math.cos(a) * r, y + math.sin(a) * r, z), (-4, 0, t)))
    m.add(whelk(3.2, (CREAM, PINK), 6).moved((0, -3.6, 29.2)))  # the spire
    m.add(tube([(18, 10.8, 18), (18.2, 10.8, 25.5)], 0.22, 4), WOOD)
    m.add(sheet([(18.2, 10.8, 25.3), (22.6, 11.6, 24.4), (18.2, 10.8, 22.6)], [(0, 1, 2)], 0.15), RED, top="#ff9a7c")
    m.add(star(2.6, "#ff7a52", 3).moved((-9, 21, 1.7)))
    for i in range(5):  # a path of little shells to the gate
        m.add(drum((0.3 + 1.6 * math.sin(i * 1.4), 20 + i * 1.6, 0.9 - i * 0.2), 0.9, 0.6, 0.6, 5), (CREAM, PINK)[i % 2], patchy=0)
    m.reach = 7
    m.tris = 850


def Pail(m):
    """A golem's beach bucket, 10 high, standing; water in it"""
    rows = [(0, 0), (5.2, 0), (5.7, 2.4), (5.72, 2.42), (6.4, 8.4), (6.45, 8.42), (7.0, 10), (6.1, 10), (5.9, 8.9), (5.88, 8.88), (0, 8.8)]
    body = paint(lathe(rows, sides=10), BLUE, sharp=60, patchy=0.03)
    row = (np.arange(len(body.V)) + 9) // 10  # a red foot, a golden rim, water
    for a, b, c in ((0, 2, RED), (5, 8, GOLD), (9, 10, "#6fe0e6")):
        body.C[(row >= a) & (row <= b)] = linear(c)
    m.add(body)
    m.add(tube(curve([(-6.8, 0, 9.4), (-6.2, 2.5, 13.5), (0, 4, 15.6), (6.2, 2.5, 13.5), (6.8, 0, 9.4)], 6), 0.32, 3, False), "#d8d2c4")
    m.shaded = 0.4
    m.tris = 300


def Spade(m):
    """Stuck in the sand, 26 long"""
    blade = sheet([(-4.4, 0, 12), (4.4, 0, 12), (4.6, 0.8, 5), (2.6, 1.2, -1), (-2.6, 1.2, -1), (-4.6, 0.8, 5), (0, -0.7, 5), (0, -0.4, 12)], [(0, 7, 6, 5), (7, 1, 2, 6), (5, 6, 3, 4), (6, 2, 3)], 0.6)
    m.add(blade, RED, top="#ff9a7c", low="#b83c34", sharp=40)
    m.add(tube([(0, -0.3, 11), (0.2, 0, 19), (0, 0.2, 25.5)], 0.85, 6), GOLD, low="#b08a3c")
    m.add(tube([(-3.6, 0.2, 25.5), (3.6, 0.2, 25.5)], 1.0, 6), RED)
    m.tris = 90


def Lighthouse(m):
    """Knee-high: 17 tall on its knoll, the keeper waves from the gallery"""
    stone(m, [ball((0, 0, -1.5), (10.5, 9.8, 4), 2), rock((1, -0.5, 1.0), (15, 14, 4), 3), rock((-8, 3, 0.4), (5, 4, 3.4), 4), rock((7.5, 5.5, 0.3), (4.4, 4, 3), 5), rock((6, -7, 0.2), (5, 4, 2.8), 6), rock((-6, -7, 0.3), (4, 4.4, 3.2), 7)], 0.6, 3.6, 100, 2, ROCK, 0.8)
    rows = [(0, 1.5), (3.0, 1.5)]
    for k in range(6):  # its bands; each border twice, so that the colours stay apart
        z = 2.6 + 1.95 * k
        r = 2.65 - 0.2 * k + 0.25 * (1 - k / 5) ** 3
        rows += [(r, z - 0.02), (r, z + 0.02)]
    tw = lathe(rows + [(1.62, 12.45), (2.6, 12.8), (2.5, 13.15), (0, 13.25)], sides=9)
    tw = paint(tw, "#fffaf0", low="#e6d3b8", sharp=60, patchy=0.03)
    band = (np.floor((tw.V[:, 2] - 2.6) / 1.95) % 2 == 0) & (tw.V[:, 2] > 2.6) & (tw.V[:, 2] < 12.36)
    tw.C[band] = linear(RED)
    tw.C[tw.V[:, 2] > 12.6] = linear("#7a6a5c")
    tw = bent(tw, 0.5, 13)
    m.add(tw.moved((1.4, -1, 0)))
    top = np.array((1.9, -1, 13.2))
    for i in range(6):
        a = i * math.pi / 3
        m.add(tube([top + (math.cos(a) * 2.2, math.sin(a) * 2.2, -0.2), top + (math.cos(a) * 2.2, math.sin(a) * 2.2, 1.1)], 0.1, 3), CREAM)
    m.glow(lathe([(0, 0), (0.95, 0.1), (0.95, 2.2), (0, 2.3)], top, 7), "#ffe2a0")
    roof = bent(wobbly(lathe([(0, -0.1), (1.7, -0.1), (2.1, -0.4), (1.4, 0.5), (0.6, 1.4), (0.15, 2.3), (0, 2.5)], sides=9), 0.05, 5), 0.5, 2.5)
    m.add(roof.moved(top + (0, 0, 2.4)), RED, top="#ff9a7c", low="#b83c34", sharp=50)
    m.add(ball(top + (0.5, 0, 5.0), 0.3, 1), GOLD)
    for z in (5.4, 8.6):
        m.glow(box((1.4 + 0.5 * (z / 13) ** 2, 1.2 - z * 0.035, z), (0.6, 0.3, 0.95), 0), "#ffe2a0")
    # The keeper's cottage and the keeper
    home = box((0, 0, 1.2), (4, 3, 2.5), 0)
    m.add(home.moved((-4.4, 1, 2), (0, 0, -20)), CREAM, low="#a58c6c", sharp=40)
    roof = sheet([(-2.5, -1.9, 0), (2.5, -1.9, 0.1), (2.3, 0, 1.6), (-2.3, 0, 1.7), (-2.5, 1.9, 0.05), (2.5, 1.9, 0)], [(0, 1, 2, 3), (3, 2, 5, 4)], 0.3)
    m.add(roof.moved((-4.4, 1, 4.3), (0, 0, -20)), RED, top="#ff9a7c", low="#b83c34", sharp=30)
    m.add(box((-3.2, 1.3, 5.6), (0.6, 0.6, 1.5), 0), "#9a8168")
    m.add(box((-3.4, 2.55, 2.9), (0.9, 0.15, 1.6), 0, (0, 0, -20)), "#6b4630")
    m.glow(box((-5.0, 2.0, 3.4), (0.8, 0.15, 0.8), 0, (0, 0, -20)), "#ffe2a0")
    k = top + (0, 1.75, 0)
    m.add(lathe([(0, 0), (0.3, 0.05), (0.26, 0.8), (0, 0.95)], k, 5), BLUE)
    m.add(ball(k + (0, 0, 1.2), 0.32, 1), "#f0d3b8", patchy=0)
    m.add(tube([k + (0.2, 0, 0.7), k + (0.8, 0, 1.6)], 0.09, 3), BLUE)
    m.add(lathe([(0.42, 0), (0.3, 0.12), (0.2, 0.35), (0, 0.4)], k + (0, 0, 1.42), 5), GOLD)
    for i in range(4):  # light stones up to the door
        m.add(ball((-2.4 + i * 0.5, 4.2 + i * 1.3, 1.7 - i * 0.42), (0.7, 0.6, 0.25), 1), STONE_TOP, patchy=0)
    m.reach = 4
    m.tris = 850


def ShellThrone(m):
    """About 60 studs: a great scallop for a back, a clam to sit on, whelks for arms. The seat is taken."""
    sand(m, [wobbly(lathe([(0, -2.7), (33, -2.7), (32, -0.6), (25, 0.4), (23.5, 2.6), (19, 3.4), (17.5, 5.6), (0, 6.2)], sides=18), 0.04, 5).moved((0, -3, 0))], 1.1, 120, (5, 0.4), 4)
    back = scallop(56, 9, 3, 6, thick=2.2, colours=(PINK, CREAM), deep=0.13)
    m.add(lighter(back, 270).moved((0, -15, 5), (6, 0, 0)))
    seat = wobbly(lathe([(0, 5), (11, 5), (12.8, 7.5), (14.6, 11.2), (14.8, 12.6), (13.2, 13.6), (11.6, 14.2), (9, 14.9), (0, 15.2)], sides=14), 0.035, 7)
    seat = paint(seat, "#ff8f98", top=CREAM, low="#d8606e", sharp=60)
    seat.C[seat.V[:, 2] > 13.5] = linear(PINK)
    m.add(seat.moved((0, -4, 0)))
    for side in (-1, 1):
        m.add(whelk(27, (CREAM, "#ff8f98"), 9).moved((side * 16.5, -9.5, 11), (-98, 0, side * 6)))
        m.add(wobbly(lathe([(0, 0), (5.2, 0), (4.6, 4.6), (4.9, 5.2), (0, 5.4)], sides=8), 0.04, 4).moved((side * 16.5, -3, 2.3)), LILAC, top="#ddd0ea", low="#8a62cc", sharp=60)
        m.add(wobbly(lathe([(0, -1), (3.8, -1), (2.9, 1), (2.5, 4.6), (3.3, 5.6), (0, 6.2)], sides=7), 0.05, 3).moved((side * 14, 19, 0)), CREAM, low="#b9a78f", sharp=60)
        m.add(ball((side * 14, 19, 9), 3.8, 2), "#f6f1fb", tris=80, top="#ffffff", low="#b9b0cc", sharp=88, patchy=0)
    # The crab, small, proud, crowned
    c, s = np.array((0, -3, 15.0)), 3.1
    shell = ball((0, 0, 0.95), (1.5, 1.2, 0.62), 2)
    shell.V[:, 1] *= 1 + 0.25 * np.cos(shell.V[:, 0] * 1.8)
    crab = [paint(shell, "#f25a3c", top="#ef8a63", low="#f0c8a8", sharp=85)]
    for side in (-1, 1):
        for i in (-1, 0, 1):
            crab.append(paint(tube([(side * 1.0, i * -0.5, 0.9), (side * 1.9, i * -0.8, 1.25), (side * 2.3, i * -1.0, 0)], [0.17, 0.14, 0.07], 4), "#f25a3c"))
        crab.append(paint(tube([(side * 1.1, 0.7, 1.1), (side * 2.0, 1.0, 2.0)], 0.2, 4), "#f25a3c"))
        claw = ball((0, 0, 0), (0.5, 0.42, 0.85), 1)
        claw.V[:, 0] += 0.3 * np.clip(claw.V[:, 2], 0, 1) * np.sign(claw.V[:, 0] + 1e-9)
        crab.append(paint(claw.moved((side * 2.2, 1.05, 2.7), (0, side * 14, 0)), "#ef8a63", top="#f6b79a"))
        crab.append(paint(tube([(side * 0.42, 0.75, 1.4), (side * 0.46, 0.9, 2.3)], 0.09, 3), "#f25a3c"))
        crab.append(paint(ball((side * 0.46, 0.92, 2.45), 0.32, 1), "#fbf8ff", patchy=0))
        crab.append(paint(ball((side * 0.46, 1.16, 2.48), 0.15, 1), "#2a2630", patchy=0))
    crown_ = lathe([(0.5, 0), (0.55, 0.45), (0.7, 0.9), (0.45, 0.5), (0, 0.5)], sides=6)
    crown_.V[::2, 2] *= 1.0
    crab.append(paint(crown_.moved((0, -0.15, 1.5)), GOLD, top="#f6dc8e", patchy=0, sharp=30))
    m.add(merged(*crab).moved(c, size=s))
    # Those who wait for an audience
    m.add(star(4, "#ff7a52", 1).moved((-9, 26, 0.3)))
    m.add(star(3, LILAC, 2).moved((5, 29, 0.3), (0, 0, 30)))
    m.reach = 10
    m.tris = 960


# ---- shells, starfish, plants, what the sea left


def Scallop(m):
    """A giant shell half in the sand, 10 high, hollow to the front; pale enough to tint"""
    m.add(scallop(11, 6, 2, 4, thick=0.5, colours=("#f2b9a6", "#fffaf2"), deep=0.2).moved((0, -1.5, -0.8), (28, 0, 8)), tris=140)
    m.add(rough_(ball((0, -0.5, -0.4), (6, 4.4, 1.1), 1), 2, 0.2), SAND, top=SAND_TOP, sharp=88, tris=36)
    m.tris = 220


def Whelk(m):
    """Lying on its side, 10 long along X"""
    m.add(whelk(10, ("#fffaf2", "#eba68e"), 8).moved((-4.4, 0, 3.1), (0, 82, 0)))
    m.add(rough_(ball((0, 0, -0.4), (5.5, 4, 1), 1), 2, 0.2), SAND, top=SAND_TOP, sharp=88, tris=36)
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
    m.add(pad, "#4cc488", top="#9ae8a0", low="#2f9c7c", sharp=60)
    for ring, (n, r, lift, c) in enumerate(((7, 2.3, 0.5, "#ffb4d0"), (5, 1.5, 1.1, "#fbeef2"))):
        for i in range(n):
            a = i * 2 * math.pi / n + ring * 0.5
            way = np.array((math.cos(a), math.sin(a), 0))
            petal = sheet([(0, 0, 0), (r * 0.55, -r * 0.3, lift * 0.6), (r, 0, lift + 0.5), (r * 0.55, r * 0.3, lift * 0.6)], [(0, 1, 2, 3)], 0.08)
            m.add(petal.moved((1.2, 0.8, 0.3), (0, 0, math.degrees(a))), c, top="#ffffff", sharp=60, patchy=0)
    m.glow(ball((1.2, 0.8, 1.1), 0.55, 1), "#ffe9a0")
    m.shaded = 0.3
    m.tris = 140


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
        m.add(Mesh(V, T), "#2fae80", top="#a6ea7c", low="#1a8468", sharp=40)
    m.add(rough_(ball((0, 0, -0.3), (4.4, 4, 0.8), 1), 2, 0.2), "#2f9e80", top="#4cc488", sharp=88)
    m.shaded = 0.25
    m.tris = 110


def Driftwood(m):
    """A bleached trunk with stumps of branches, 20 long along X"""
    trunk = tube(curve([(-10, 0, 1.1), (-4, 0.6, 1.5), (3, -0.3, 1.9), (10, 0.5, 3.0)], 7), [1.7, 1.45, 1.3, 1.2, 1.05, 0.9, 0.7], 6)
    m.add(rough_(trunk, 1.5, 0.12), DRIFT, top="#e6dccb", low="#8f8270", sharp=60)
    for p, tip, r in (((3, 0, 2), (6, 3, 6.5), 0.7), ((-3.5, 0.3, 1.6), (-6, -3.5, 4.2), 0.6), ((7.5, 0.2, 2.6), (9.5, -2, 5.6), 0.4)):
        m.add(tube([p, tip], [r, r * 0.5], 4), "#d8ccb8", low="#8f8270")
    m.add(lathe([(0, 0), (2.2, 0.3), (1.9, 0.5), (0, 0.6)], (-10.2, 0, 1.1), 6, (0, -86, 0)), "#b3a48c")
    m.shaded = 0.45
    m.tris = 110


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
    hull = paint(hull.moved((0, 0, 4.4)), "#b97a48", low="#7a4c30", top="#e6b878", sharp=60)
    hull.C[(hull.V[:, 2] > 4.6) & (hull.V[:, 2] < 5.6)] = linear(RED)
    m.add(hull, tris=140)
    m.add(box((0, -6.5, 7.6), (6, 6.4, 3.2), 0.5), CREAM, low="#b9a78f", sharp=40)
    m.add(sheet([(-3.6, -10.2, 0), (3.6, -10.2, 0), (3.6, -2.9, 0), (-3.6, -2.9, 0), (0, -10.2, 0.9), (0, -2.9, 0.9)], [(0, 4, 5, 3), (4, 1, 2, 5)], 0.3).moved((0, 0, 9.2)), RED, top="#ff9a7c")
    m.add(tube([(0, 1.5, 5), (0.3, 1.5, 15), (0, 1.8, 26)], [0.6, 0.5, 0.35], 5), WOOD, low=WOOD_LOW)
    m.add(tube([(-6, 1.6, 21.5), (6, 1.6, 21.8)], 0.3, 4), WOOD)
    sail = sheet([(-5.8, 0, 12), (0, 1.6, 10.6), (5.8, 0, 12), (5.6, 0, 9.8), (0, 2.4, 4.6), (-5.6, 0, 9.8), (5.2, 0, 0.6), (0, 1.8, 0), (-5.2, 0, 0.6)], [(0, 5, 4, 1), (1, 4, 3, 2), (5, 8, 7, 4), (4, 7, 6, 3)], 0.14)
    m.add(sail.moved((0, 1.9, 9.8)), "#f4efe2", low="#d8cdb6", sharp=70)
    m.add(sheet([(0, 1.8, 26), (0.4, -2.4, 25.4), (0, 1.8, 24.4)], [(0, 1, 2)], 0.12), GOLD)
    m.shaded = 0.45
    m.tris = 230


def Rod(m):
    """A giant's fishing rod on its forked sticks: the butt 12 behind, the tip 46 ahead and 44 up"""
    butt, tip = np.array((0, -12, 1.0)), np.array((0.0, 46, 44))
    P = curve([butt, butt + (tip - butt) * 0.34 + (0, 0, 1.5), butt + (tip - butt) * 0.7 + (0, 0, 1.2), tip], 8)
    m.add(tube(P, np.linspace(1.7, 0.6, 8), 6), "#cf9f62", top="#efcb92", low=WOOD_LOW, sharp=60)
    rest = butt + (tip - butt) * 0.34 + (0, 0, 1.2)
    for side in (-1, 1):
        m.add(tube(curve([(side * 5.5, 8, -2), (side * 1.5, rest[1] - 0.3, rest[2] - 6), rest + (side * -3.2, 0.4, 5)], 5), [1.4, 1.25, 1.1, 0.95, 0.7], 5), BARK, top="#93704a", low=BARK_LOW, sharp=60)
    reel = butt + (tip - butt) * 0.16
    m.add(lathe([(0, -2.6), (3.6, -2.6), (3.7, -1.8), (2.2, -1.5), (2.2, 1.5), (3.7, 1.8), (3.6, 2.6), (0, 2.6)], reel + (0, 0, -3.2), 9, (0, 90, 0)), GOLD, top="#f2d68e", low="#c08a30", sharp=40)
    m.add(tube([reel + (3.2, 0, -3.2), reel + (4.6, 0, -3.2), reel + (4.6, 1.8, -1.6)], 0.4, 4), "#5d564d")
    for t in (0.5, 0.75, 0.98):  # rings for the line
        p = butt + (tip - butt) * t + (0, 0, 1.8 - t)
        m.add(lathe([(0.9, -0.2), (1.2, 0), (0.9, 0.2)], p + (0, 0, 1.1), 5, (50, 0, 0)), "#5d564d")
    m.reach = 5
    m.tris = 190


def Float(m):
    """A round float, 2 across, the water line at 0; pale, to be tinted. Also a lamp on a buoy."""
    f = wobbly(lathe([(0, -1.0), (0.6, -0.85), (1.0, -0.1), (0.95, 0.4), (0.6, 0.85), (0.22, 1.05), (0.2, 1.4), (0, 1.45)], sides=9), 0.03, 3)
    f = paint(f, "#f2ede4", top="#ffffff", low="#c9c0b6", sharp=80, patchy=0.04)
    f.C[np.abs(f.V[:, 2] - 0.15) < 0.2] *= 0.72
    m.add(f)
    m.shaded = 0.3
    m.tris = 90


def Clam(m):
    """A shell big enough to sleep in, 19 across, the hinge at the back; its flesh is a cushion"""
    bowl = wobbly(lathe([(0, -1), (6.5, -0.8), (9.2, 1.2), (9.9, 3.4), (9.5, 4.3), (8.2, 4.5), (0, 4.9)], sides=14), 0.045, 7)
    bowl = paint(bowl, "#d9cfc4", top="#f3ebe0", low="#b8a48e", sharp=60)
    a = np.arctan2(bowl.V[:, 1], bowl.V[:, 0])
    bowl.C *= (0.86 + 0.14 * np.cos(a * 7))[:, None]
    bowl.C[(bowl.V[:, 2] > 4.4) & (np.linalg.norm(bowl.V[:, :2], axis=1) < 8.5)] = linear("#f4e3d6")
    m.add(bowl)
    m.add(ball((0, -9, 5.8), (3.4, 2.6, 2.6), 1), "#b9aa9c", low="#b8a48e", sharp=85)  # the hinge
    m.tris = 120


def ClamLid(m):
    """The lid of the clam: its hinge at 0, 0, 0, it reaches 19 to the front"""
    lid = lathe([(0, 2.6), (9.6, 0), (9.9, 0.5), (8.4, 2.9), (4.4, 4.4), (0, 4.8)], sides=16)
    ring = np.arange(len(lid.V)) - 1
    rib = (ring >= 0) & (ring < 64) & (ring % 16 % 2 == 0)  # ribs from the hinge to a scalloped rim
    lid.V[rib] *= (1.07, 1.07, 1.12)
    lid = paint(lid, "#fbf4ec", top="#ffffff", low="#eadfd4", sharp=25)
    lid.C[~rib] *= 0.8
    lid.V[:, 1] = np.maximum(lid.V[:, 1], -9.5)
    m.add(lid.moved((0, 9.5, 0)))
    m.shaded = 0.4
    m.tris = 170


def NetPost(m):
    """A post in the water with a striped ball on top: the water at 0, the ball at 9, the foot 22 down"""
    m.add(tube(curve([(0.6, 0, -22), (0, 0.3, -8), (0.2, 0, 2), (0, 0, 8.2)], 5), [1.5, 1.35, 1.25, 1.15, 1.05], 6), WOOD, top="#b99668", low=WOOD_LOW, sharp=60)
    top = paint(ball((0, 0, 9.4), 2.3, 2), "#f4efe6", top="#ffffff", low="#b9b0a4", sharp=85, patchy=0.03)
    top.C[np.sin(np.arctan2(top.V[:, 1], top.V[:, 0]) * 3 + top.V[:, 2] * 0.9) > 0.1] *= linear("#ff6f60") / linear("#f4efe6")
    m.add(top, tris=70)
    m.add(tube(curve([(1.3, 0, 3.2), (0, 1.3, 3.0), (-1.3, 0, 2.8), (0, -1.3, 3.0), (1.3, 0, 3.2)], 7), 0.28, 3, False), "#d8c8a0")
    m.tris = 90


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


def Rope(m):
    """10 long to the front, both ends at 0, it sags by 1 between them; stretch it"""
    line = tube([(0, t * 10, 0) for t in np.linspace(0, 1, 7)], 0.4, 4, False)
    t = line.V[:, 1] / 10
    line.V[:, 2] = line.V[:, 2] * 0.35 - 4 * t * (1 - t)
    m.add(line, "#f2e2b8", low="#d8b878", patchy=0)
    m.shaded = 0.1


def Ring(m):
    """A target of crushed shells on the sand, 17 to its rim"""
    ring = lathe([(0, 0.55), (5.6, 0.5), (5.65, 0.5), (11.4, 0.45), (11.45, 0.45), (16, 0.35), (17.5, -0.6)], sides=12)
    ring = paint(wobbly(ring, 0.03, 5), CREAM, sharp=85, patchy=0.05)
    row = (np.arange(len(ring.V)) + 11) // 12  # red heart, pale band, red rim
    ring.C[(row <= 1) | (row >= 4)] = linear(RED)
    m.add(ring)
    m.shaded = 0.1


def Flag(m):
    """A crooked driftwood pole 13 high with a swallow-tailed cloth to +X, pale, to be tinted"""
    m.add(tube([(0, 0, -1), (0.35, 0, 6), (0, 0, 13)], [0.45, 0.38, 0.28], 4), DRIFT, patchy=0, sharp=60)
    m.add(sheet([(0.1, 0, 12.6), (3.2, 0.7, 12.1), (6.4, -0.5, 12.4), (4.9, 0, 10.6), (6.2, -0.4, 8.8), (3, 0.7, 8.6), (0.1, 0, 8.4)], [(0, 6, 5, 1), (1, 5, 3), (1, 3, 2), (3, 5, 4)], 0.16), "#fffdf6", low="#f0e6da", patchy=0)
    m.shaded = 0.1
