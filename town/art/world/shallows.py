"""Coral Shallows: the Wader in the sea, his seat and his footprints, the harbour of Waderslee, sea pines and reefs."""
# set: WorldShallows
from functools import lru_cache

from model import *

ROUGH = "WaderBody WaderArm WaderHead WaderSeat Quay FireTower Flagstone TideStone FireRing".split()  # rough stone in the game (Plaster), the rest is smooth
from model import _noise
from nature import foliage
from rest import cushion, fitted, lump

WOOD, WOOD_TOP, WOOD_LOW = "#8f7356", "#b59a78", "#54412f"
IRON = "#3a332c"
WHITE = "#ffffff"
WET, WEED, SALT = "#6f745b", "#3f4d3c", "#dcd3bb"
OLIVE = ("#64803d", "#a9b45e", "#374f2f")
SIZE = 1.2  # of the Wader against the measures below


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[:, None]


def tides(parts, line=0.0, high=1.0):
    """What the sea leaves on stone that stands in it: a dark wet foot, weed, over it a pale line of salt"""
    for part in parts:
        z = (part.V[:, 2] - line + _noise(part.V, 9 * high, 2) * 3.4 * high) / high
        part.C = mix(part.C, linear(SALT), np.exp(-(((z - 19) / 2.6) ** 2)) * 0.7)
        part.C = mix(part.C, linear(WET), np.clip((16.5 - z) / 3, 0, 1) * 0.75)
        part.C = mix(part.C, linear(WEED), np.clip((8 - z) / 4, 0, 1) * 0.72)


def skinned(*meshes):
    whole = merged(*[Mesh(k.V, k.T) for k in meshes])
    return BVHTree.FromPolygons(whole.V.tolist(), whole.T.tolist())


def hit(tree, start, way):
    p, n, _, _ = tree.ray_cast(Vector(start), Vector(way))
    return None if p is None else (np.array(p), np.array(n))


RUNES = [
    [[(0, -1), (0, 1)], [(0, 0.9), (0.6, 0.3), (0, -0.2)]],
    [[(-0.5, -1), (-0.5, 1), (0.5, 0.2), (0.5, -1)]],
    [[(0, -1), (0, 1)], [(-0.6, 0.4), (0, 1), (0.6, 0.4)]],
    [[(-0.5, -1), (0.5, 1)], [(-0.5, 1), (0.5, -1)]],
    [[(0, -1), (0, 1)], [(0, 0.8), (0.6, 0.45)], [(0, 0.2), (0.6, -0.15)]],
]


def strokes(m, tree, rune, at, way, right, up, size, r):
    """A rune cast along `way` on the skin. White: the game tints it, dark stone or a glow"""
    at, way, right, up = (np.array(v, float) for v in (at, way, right, up))
    for line in rune:
        line = np.array(line, float)
        dense = np.concatenate([np.linspace(a, b, 4)[: 4 if k == len(line) - 2 else 3] for k, (a, b) in enumerate(zip(line, line[1:]))])
        got = [hit(tree, at + right * u * size + up * v * size - way * 60, way) for u, v in dense]
        got = [g[0] + g[1] * r * 0.2 for g in got if g]
        if len(got) > 1:
            m.add(tube(got, r, 3, False), WHITE, patchy=0, sharp=80)


# ---- the Wader. 0 is the water line; he looks along +Y, his right hand (+X) lies on the water


def wader_head():
    """His head, its middle at 0, looking along +Y: asleep on his feet"""
    h = Model("head")
    fitted(h, [rock((0, -4, 4), (37, 36, 42), 1, cuts=20), rock((0, -2, 17), (39, 35, 15), 2), rock((0, 2, -14), (26, 26, 14), 6)], 1.1, 13.5, each=12, core=60, seed=5, gap=0.03, deep=0.1, joint="#6d7548", mossy=0.72)
    brow = curve([(-16.5, 9, 5), (-11, 15.5, 7.4), (-4.5, 18.6, 8.2), (0, 18.2, 7.4), (4.5, 18.6, 8.2), (11, 15.5, 7.4), (16.5, 9, 5)], 17)
    face = [
        rock((0, 8, -1), (31, 21, 34), 3, rough=0.02), rock((0, 9.5, -14), (23, 17, 13), 4, rough=0.02), ball((0, 14.6, -18), (7.5, 4.2, 4), 2),
        tube(brow, np.interp(np.arange(17), (0, 4, 8, 12, 16), (1.8, 3.1, 2.6, 3.1, 1.8)), 9),
        tube([(0, 16, 8), (0, 19.6, 2), (0, 22.4, -4), (0, 18.5, -6.4)], [2.3, 2.5, 3.1, 2.4], 9),
        ball((-2.9, 19.2, -4.8), (2.2, 2.6, 2.0), 2), ball((2.9, 19.2, -4.8), (2.2, 2.6, 2.0), 2),
        ball((0, 18.2, -10.9), (6.0, 2.4, 1.25), 2), ball((0, 17.9, -13.5), (5.0, 2.4, 1.5), 2),
    ]
    for s in (-1, 1):
        face += [ball((s * 10, 13.6, -4.4), (5.2, 4.6, 4.4), 2)]
    h.add(fused(face, 0.6, 3), ROCK, tris=500, top=ROCK_TOP, low=ROCK_LOW, sharp=46)
    for s in (-1, 1):
        # the closed eye: a lid under the brow, its lashes one long dark line that sinks in the middle
        middle, r = np.array((s * 7.7, 14.8, 1.6)), np.array((5.0, 4.0, 3.9))
        h.add(ball(middle, r, 2), ROCK, tris=50, top=ROCK_TOP, low=ROCK_LOW, sharp=88, patchy=0.05)
        a = np.radians(np.linspace(-70, 70, 7))
        drop = np.radians(-36 + 14 * (a / a[-1]) ** 2)
        lash = middle + r * np.stack([np.sin(a) * np.cos(drop), np.cos(a) * np.cos(drop), np.sin(drop)], -1) * 1.03
        h.add(tube(lash, [0.2, 0.45, 0.6, 0.65, 0.6, 0.45, 0.2], 3, False), CRACK, patchy=0, sharp=88)
        lump(h, (s * 19, -2, 0), (5, 10, 13), 11 + s, 40)
        mouth = [(s * 5.6, 18.0, -12.4), (s * 3, 19.8, -12.2), (0, 20.2, -12.2)]
        h.add(tube(curve(mouth, 4), [0.2, 0.4, 0.5, 0.5], 3, False), CRACK, patchy=0, sharp=88)
    lump(h, (0, 11, 14), (28, 13, 13), 40, 70, (-18, 0, 0), mossy=2)
    cushion(h, (-2, -6, 22), (14, 13, 3.6), 4, tris=70)
    return h


@lru_cache
def wader():
    """{ Body, Arm, Head } as lists of painted parts, and a tree of all of them"""
    how = dict(gap=0.03, deep=0.1, bulge=0.035, joint="#6d7548", mossy=0.72)
    body, arm = Model("body"), Model("arm")
    fitted(body, [
        rock((0, -4, 14), (90, 60, 104), 1, cuts=20),
        rock((4, -4, -8), (112, 76, 62), 21, cuts=18),
        rock((0, -7, 50), (100, 50, 46), 2, cuts=18),
        rock((0, 3, 76), (32, 32, 34), 3),  # neck
        rock((51, -3, 54), (44, 46, 42), 4, cuts=18),
        rock((-51, -3, 54), (44, 46, 42), 5, cuts=18),
        rock((-62, 6, 28), (32, 38, 50), 10),  # the left arm hangs into the sea
        rock((-64, 14, -4), (30, 34, 50), 11),
    ], 2.0, 17, each=14, core=220, seed=3, **how)
    # the right one reaches out and rests on the water
    fitted(arm, [
        rock((57, 6, 47), (34, 36, 34), 6, cuts=16),
        rock((61, 20, 42), (32, 46, 32), 6, cuts=16),
        rock((66, 40, 32), (31, 34, 30), 7),
        rock((65, 60, 20), (27, 40, 24), 8),
        rock((62, 78, 9), (24, 26, 18), 9),
    ], 1.5, 14.5, each=13, core=80, seed=4, **how)
    # the hand: a broad back and four fingers that lie on the water, the thumb apart
    fitted(arm, [rock((61, 93, 3), (29, 28, 12), 12)], 1.0, 10.5, each=11, core=26, seed=4)
    for i, (x, long, turn) in enumerate(((50.5, 21, 7), (57.5, 25, 2), (65, 24, -4), (72, 19, -10))):
        a = math.radians(turn)
        for k, (t, h) in enumerate(((4, 2.4), (4 + long * 0.5, 0.8))):
            lump(arm, (x - math.sin(a) * t, 104 + math.cos(a) * t, h), (7.2 - k * 0.8, long * 0.58, 7 - k), 20 + i * 2 + k, 24, (-8 - k * 6, 0, turn), mossy=0.9)
    lump(arm, (45, 90, 1.5), (8, 20, 7), 31, 34, (-6, 0, 30), mossy=0.9)
    head = [p.moved((2, 12, 92), (-12, 0, -34)) for p in wader_head().parts]  # bowed a little, turned a little to the land
    out = {"Body": body.parts, "Arm": arm.parts, "Head": head}
    for parts in out.values():
        for part in parts:  # the moss is older and calmer than a golem's
            green = np.clip((part.C[:, 1] - part.C[:, 0] * 1.02) / 0.12, 0, 1)
            part.C = mix(part.C, linear("#93a24a") * (0.75 + 0.5 * np.clip(part.normals()[:, 2:], 0, 1)), green * 0.8)
        tides(parts)
    out = {k: [p.moved(size=SIZE) for p in v] for k, v in out.items()}
    return out, skinned(*[p for v in out.values() for p in v])


def _wader(m, name):
    m.parts += wader()[0][name]
    m.reach, m.tris = 30, 9999


def WaderBody(m):
    """Shoulders, chest, neck and his left arm; the foot goes 48 under the water"""
    _wader(m, "Body")


def WaderArm(m):
    """His right arm, the hand on the water: between it and him boats sail through"""
    _wader(m, "Arm")


def WaderHead(m):
    _wader(m, "Head")


def _rune(m, rune, at, way, right, size, r):
    strokes(m, wader()[1], RUNES[rune], np.array(at) * SIZE, way, right, (0, 0, 1), size * SIZE, r * SIZE)
    m.tris, m.shaded = 999, 0


def WaderRune1(m):
    """The first to wake, on the shoulder that the village sees; white, to be tinted"""
    _rune(m, 0, (80, -8, 60), (-1, 0, 0), (0, 1, 0), 5, 0.7)


def WaderRune2(m):
    _rune(m, 1, (80, -5, 46), (-1, 0, 0), (0, 1, 0), 5, 0.7)


def WaderRune3(m):
    """The arrow on his arm, and three on his chest for whoever comes by sea"""
    _rune(m, 2, (80, 9, 41), (-1, 0, 0), (0, 1, 0), 5, 0.7)
    for i, (x, z) in enumerate(((17, 46), (2, 42), (-14, 45))):
        _rune(m, i + 1, (x, 60, z), (0, -1, 0), (-1, 0, 0), 6, 0.75)


def WaderSeat(m):
    """Where he sat before he went in: a block 34 wide and 20 deep with a worn hollow, a broken back behind it; looks to the front"""
    seat = fused([box((0, 2, 4), (33, 21, 17), 3), rock((-9, -8, 13), (17, 11, 32), 4, cuts=20), rock((8, -9, 9), (18, 10, 25), 7, cuts=20)], 0.7, 2)
    seat.V[:, 2] -= 2.2 * np.exp(-((seat.V[:, 0] / 10) ** 2) - ((seat.V[:, 1] - 4) / 8) ** 2) * (seat.V[:, 2] > 8)
    fitted(m, [seat], 0.7, 9, each=13, core=60, seed=2, gap=0.045, deep=0.1, mossy=0.8, joint="#6d7548")
    cushion(m, (-10, -8, 28.4), (7, 4.4, 1.6), 1, tris=40)
    cushion(m, (13, 8, 11.6), (4.4, 4, 1.2), 2, tris=30)
    m.tris = 420


def SeatRune(m):
    """The rune on the front of the seat; white, to be tinted"""
    s = Model("s")
    WaderSeat(s)
    tree = skinned(*s.parts)
    for i, x in enumerate((8, 0, -8)):
        strokes(m, tree, RUNES[(4, 0, 1)[i]], (x, 40, 5.8), (0, -1, 0), (-1, 0, 0), (0, 0, 1), 2.5, 0.36)
    m.shaded = 0


def Footprint(m):
    """One of his footprints, 40 long, toes to the front, a raised rim of sand and the tide in it. Lies on level ground"""
    n = 22
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    y = np.cos(a) * 19
    x = np.sin(a) * (7.4 + 2.0 * np.tanh(y / 7)) + 1.2 * np.cos(y / 12)
    rows = [(1.3, -0.7, "#ecdcb4"), (1.14, 0.75, "#f3e6c4"), (1.0, 0.5, "#cbb184"), (0.9, 0.12, "#b79c6e"), (0.87, 0.13, "#7fd6d2")]
    V, C = [], []
    for k, z, c in rows:
        V += list(np.stack([x * k + 0 * y, y * (1 + (k - 1) * 0.5), z + 0.12 * np.sin(a * 5) * (z > 0.4)], -1))
        C += [linear(c)] * n
    V.append((0, 0, 0.14))
    C.append(linear("#4fbfc4"))
    T = []
    for r in range(len(rows) - 1):
        for i in range(n):
            j = (i + 1) % n
            p, q = r * n, r * n + n
            T += [(p + i, q + j, p + j), (p + i, q + i, q + j)]
    T += [(len(V) - 1, 4 * n + (i + 1) % n, 4 * n + i) for i in range(n)]
    mesh = Mesh(V, T, np.array(C), np.full(len(V), 80.0))
    if mesh.normals()[-1][2] < 0:
        mesh.T = mesh.T[:, ::-1]
    m.add(mesh)
    m.shaded = 0
    m.tris = 260


# ---- the old stones


def Flagstone(m):
    """One slab of the giants' causeway, 17 across, its top at 0"""
    m.add(lighter(rock((0, 0, -2.4), (17, 13, 5), 3, cuts=22, detail=3, rough=0.02), 80), "#a99b80", top="#cfc0a0", low="#5d6450", sharp=40)
    m.tris = 80


def TideStone(m):
    """A standing stone at the sea, 14 high over the sand and 4 under it"""
    s = rock((0, 0, 5), (6.4, 4.2, 18.5), 8, cuts=20, rough=0.02)
    m.add(s, ROCK, tris=130, top=ROCK_TOP, low="#6a705a", moss=MOSS, mossy=0.7, sharp=40)
    m.tris = 130


def TideRune(m):
    """The two runes of the TideStone; white, to be tinted"""
    s = Model("s")
    TideStone(s)
    for i, z in enumerate((9.8, 6.0)):
        strokes(m, skinned(*s.parts), RUNES[i + 2], (0, 40, z), (0, -1, 0), (-1, 0, 0), (0, 0, 1), 1.35, 0.24)
    m.shaded = 0


def FireRing(m):
    """The old fire place on the last sand: hewn blocks in a ring 17 across, charred wood in it; the fire is Fire"""
    for i in range(9):
        a = i * math.tau / 9 + 0.2
        m.add(rock((7.2 * math.cos(a), 7.2 * math.sin(a), 0.9), (4.6, 3.2, 3.6), i, cuts=16, detail=2).moved(), ROCK, tris=24, top=ROCK_TOP, low=ROCK_LOW, moss=MOSS, mossy=0.86, sharp=40, seed=i)
    m.add(lathe([(6.4, -0.6), (5.6, 0.35), (0, 0.6)], sides=9), "#5a4c3f", low="#8a7455", patchy=0.3)
    for i in range(4):
        a = i * math.pi / 4 + 0.3
        c, s = math.cos(a), math.sin(a)
        m.add(tube([(-4 * c, -4 * s, 0.6), (3.4 * c, 3.4 * s, 2.6)], 0.62, 5), "#4b382a", low="#2c241d", patchy=0.3)
    m.tris = 340


def Fire(m):
    """Three flames, 5 high"""
    for i, (r, h, c) in enumerate(((1.9, 5.2, "#ff8a2c"), (1.25, 4.2, "#ffbe4a"), (1.15, 3.4, "#ff9a3a"))):
        a = i * 2.1
        flame = lathe([(0, 0), (r, h * 0.22), (r * 0.62, h * 0.55), (0, h)], sides=6)
        m.glow(flame.moved((0.8 * math.cos(a) * (i > 0), 0.8 * math.sin(a) * (i > 0), 0), (8 * math.sin(a), 8 * math.cos(a), 0)), c)


# ---- the harbour


def Quay(m):
    """24 of harbour wall along X, the water at +Y; its top at 0, 16 deep"""
    fitted(m, [box((0, 0, -8), (25, 5.4, 16), 0.6)], 0.7, 4.7, each=10, core=30, seed=7, gap=0.045, deep=0.1, mossy=0.85, joint="#6d6650")
    tides(m.parts, -13.5, 0.42)
    m.tris = 420


def FireTower(m):
    """The fire tower at the end of the mole: 26 to its rim, round, of sea stones, an iron basket on it. Foot 14 under 0.
    The fire is Fire, at 24.6"""
    fitted(m, [lathe([(0, -14), (7.6, -14), (6.6, 0), (5.4, 9), (4.7, 16), (4.3, 21), (0, 21)], sides=20)], 0.6, 4.2, each=9, core=70, seed=2, gap=0.045, deep=0.1, mossy=0.9, joint="#7d735c")
    tides(m.parts, -11.5, 0.42)
    m.add(drum((0, 0, 20.6), 5.6, 1.0, 5.8, sides=10), "#8b7d64", top="#c8bb9d")
    for i in range(8):
        a = i * math.pi / 4
        m.add(box((5.0 * math.cos(a), 5.0 * math.sin(a), 22.3), (2.0, 1.2, 1.7), 0, (0, 0, math.degrees(a) + 90)), ROCK, top=ROCK_TOP, patchy=0.2, seed=i, sharp=30)
    for i in range(6):
        a = i * math.pi / 3
        m.add(tube([(0.9 * math.cos(a), 0.9 * math.sin(a), 21.4), (2.6 * math.cos(a), 2.6 * math.sin(a), 26)], 0.2, 3, False), IRON, patchy=0)
    m.add(lathe([(0.8, 21), (0.9, 23.6), (2.0, 24.4), (0, 24.6)], sides=6), IRON, top="#5a3d28")
    m.add(box((0, 5.9, 1.8), (2.4, 1.6, 3.8), 0, (6, 0, 0)), "#4b382a", patchy=0.1)
    m.tris = 900


# ---- what grows there


def SeaPine(m):
    """The pine of these shores: the wind has laid its crown flat. 26 high, it leans to +X"""
    m.add(tube(curve([(0, 0, -1.5), (0.6, 0.3, 6), (3.2, 0, 13), (4.4, 0, 20)], 6), np.linspace(1.2, 0.6, 6), 6), "#8a6a52", low="#5a4334", patchy=0.25)
    for tip, r in (((8.4, 1.5, 21), 0.45), ((-1.5, -1, 20.5), 0.45), ((5, 4, 21.5), 0.36)):
        m.add(tube(curve([(3.2, 0, 13.4), (np.array(tip) + (4, 0, 14)) / 2, tip], 3), [r, r * 0.8, r * 0.5], 4, False), "#8a6a52", low="#5a4334")
    foliage(m, [((4.4, 0, 22.4), (7.2, 6.2, 3.1), 40), ((9.6, 1.4, 21.4), (5, 4.4, 2.2), 22), ((-1.8, -1, 21.2), (5, 4.4, 2.2), 22), ((5, 5.4, 21.6), (4.4, 3.8, 2), 17), ((5, -5.2, 21.4), (4.6, 4, 2.1), 17)], OLIVE, 5)
    m.tris = 780


CORALS = ("#b4655a", "#b98d52", "#93566a", "#bb8772")


def _reef(m, wide, count, seed, tris):
    rng = np.random.default_rng(seed)
    m.add(lighter(rough_(fused([rock((0, 0, -0.6), (wide, wide * 0.72, 3.4), seed), rock((wide * 0.3, wide * 0.18, 0), (wide * 0.46, wide * 0.4, 4), seed + 1)], 0.5), 2, 0.4, 1), 90), "#7d6f5c", top="#a08a6c", low="#4d4a42", sharp=60)
    for i in range(count):
        a, r = i * 2.4 + seed, wide * 0.41 * math.sqrt((i + 0.4) / count)
        at, c = (r * math.cos(a) * 1.05, r * math.sin(a) * 0.76, 0.9), CORALS[(i + seed) % 4]
        if i % 3:
            m.add(rough_(ball(at, (rng.uniform(1.1, 2.0), rng.uniform(1.1, 1.9), rng.uniform(0.9, 1.4)), 1), 0.8, 0.25, i), c, tris=26, low="#5b4640", patchy=0.35, seed=i, sharp=80)
        else:
            for k in range(4):
                w = np.array((rng.normal() * 0.7, rng.normal() * 0.7, 1.6))
                m.add(tube([at, np.array(at) + w * 0.7, np.array(at) + w * 1.4], [0.42, 0.32, 0.14], 4, False), c, top="#c99c80", low="#5b4640")
    m.tris = tris


def Reef(m):
    """A natural reef as it grows under the surface: 16 across, 3 high; brown stone, dull rose and ochre"""
    _reef(m, 15, 14, 3, 470)


def ReefSmall(m):
    _reef(m, 8.5, 6, 8, 260)


# ---- also used at places of other areas (Gather/Fish, Clay, Coal)


def Spade(m):
    """A worn spade, stuck in the ground, 26 long"""
    blade = sheet([(-4.4, 0, 12), (4.4, 0, 12), (4.6, 0.8, 5), (2.6, 1.2, -1), (-2.6, 1.2, -1), (-4.6, 0.8, 5), (0, -0.7, 5), (0, -0.4, 12)], [(0, 7, 6, 5), (7, 1, 2, 6), (5, 6, 3, 4), (6, 2, 3)], 0.6)
    m.add(blade, "#6b6a66", top="#94928c", low="#4d4b47", sharp=40)
    m.add(tube([(0, -0.3, 11), (0.2, 0, 19), (0, 0.2, 25.5)], 0.85, 6), WOOD, low=WOOD_LOW)
    m.add(tube([(-3.6, 0.2, 25.5), (3.6, 0.2, 25.5)], 1.0, 6), WOOD_LOW)
    m.tris = 90


def NetPost(m):
    """A weathered post in the water with a rope round it: the water at 0, its head at 9.4, the foot 22 down"""
    m.add(tube(curve([(0.6, 0, -22), (0, 0.3, -8), (0.2, 0, 2), (0, 0, 9.4)], 5), [1.4, 1.3, 1.15, 1.05, 0.9], 6), WOOD, top=WOOD_TOP, low=WEED, sharp=60)
    for z in (6.4, 7.1):
        m.add(tube([(1.25 * math.cos(a), 1.25 * math.sin(a), z) for a in np.linspace(0, 2 * math.pi, 7)], 0.32, 3, False), "#b9a47c", patchy=0)
    m.tris = 120


def Net(m):
    """A net between two posts: 13 long along X, hangs from 0 down to -9. Meshes of twine, so that one sees through"""
    top = lambda u: -1.6 * math.sin(u * math.pi)
    spot = lambda u, v: ((u - 0.5) * 13, 0.7 * math.sin(v * 2.4 + u * 5), top(u) + (-9 + 0.8 * math.sin(u * 7) - top(u)) * v)
    m.add(tube([spot(u, 0) for u in np.linspace(0, 1, 5)], 0.16, 3, False), "#b9a47c", patchy=0)
    for k in range(-3, 6):
        for s in (1, -1):
            pts = [(u, v) for v in np.linspace(0, 1, 4) for u in [k / 5 + v * 0.62 if s > 0 else 1 - k / 5 - v * 0.62] if -0.02 <= u <= 1.02]
            if len(pts) > 1:
                m.add(tube([spot(*pts[0]), spot(*pts[len(pts) // 2]), spot(*pts[-1])] if len(pts) > 2 else [spot(*p) for p in pts], 0.075, 3, False), "#a08c68", patchy=0)
    m.shaded = 0
    m.tris = 240


def Float(m):
    """A cork float, 2 across, the water line at 0, brown so that every tint stays quiet"""
    m.add(lathe([(0, -0.9), (0.75, -0.7), (1.0, 0), (0.75, 0.7), (0, 0.9)], sides=7), "#b3916a", top="#cdb088", low="#7a6047", sharp=80)
    m.shaded = 0.3
    m.tris = 60
