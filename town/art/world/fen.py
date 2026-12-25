"""The Weeping Fen: great willows, houses on stilts, the drowned mill and its fair wheel, the old boot, frogs of stone."""
# set: WorldFen
from model import *

ROUGH = "FrogBody FrogHead YardFloor Kiln Bricks".split()  # rough stone in the game (Plaster), the rest is smooth

# The fen's own hue: spring greens that turn to teal, light stone, honey wood, bright cloth
OLIVE = ("#6cbf4e", "#c9ee6a", "#2f9d72")
WET, WET_TOP, WET_LOW = "#bcbcac", ROCK_TOP, "#8c9484"
WOOD, WOOD_LOW, PLANK = "#a8713f", "#76502f", "#d9ab6c"
THATCH, THATCH_TOP, THATCH_LOW = "#e0b850", "#f7dd86", "#b3893a"
RED, CREAM, GOLD = "#e8553f", "#fbf0d4", "#ffd257"
PLASTER = "#f6e8c6"
CLAY, CLAY_LOW = "#df7c4c", "#b05833"
TAU = 2 * math.pi


def ring(i, n, r, z=0.0, turn=0.0):
    a = i * TAU / n + turn
    return np.array((r * math.cos(a), r * math.sin(a), z))


def cut(mesh, keep):
    """The triangles of a mesh for which keep is true, with their own corners"""
    T = mesh.T[keep]
    used = np.unique(T)
    index = np.zeros(len(mesh.V), int)
    index[used] = np.arange(len(used))
    return Mesh(mesh.V[used], index[T])


def lock(at, a, start, rim, drop, wide, flare, rng):
    """One long lock of leaves: it begins on the crown, flows over the rim and hangs down to a point. 24 triangles"""
    o, t = np.array((math.cos(a), math.sin(a), 0)), np.array((-math.sin(a), math.cos(a), 0))
    rx, ry, rz = rim
    e = np.array((rx, ry, 1))
    at = np.asarray(at)
    sway = rng.uniform(-0.6, 0.6) * wide
    path = [(start, rz * 0.66, 0.5), (0.98, rz * 0.12, 1.0), (1.02 + flare * 0.3, -drop * 0.42, 0.95), (1.0 + flare * 0.7, -drop * 0.8, 0.7)]
    V, T = [at + o * e * start * 0.8 + (0, 0, rz * 0.8)], []
    for i, (out, z, w) in enumerate(path):
        c = at + o * e * out + (0, 0, z) + t * sway * (i / 4) ** 2
        n = o * 0.5 + (0, 0, 0.85) if i == 0 else o
        V += [c + n * wide * 0.6 * w, c + t * wide * w - n * wide * 0.15, c - t * wide * w - n * wide * 0.15]
    V.append(at + o * e * (1 + flare) + (0, 0, -drop) + t * sway)
    T += [(0, 1 + k, 1 + (k + 1) % 3) for k in range(3)]
    for i in range(3):
        for k in range(3):
            p, q = 1 + i * 3 + k, 1 + i * 3 + (k + 1) % 3
            T += [(p, p + 3, q + 3), (p, q + 3, q)]
    T += [(13, 10 + (k + 1) % 3, 10 + k) for k in range(3)]
    return Mesh(V, T)


def weep(at, r, drop, seed=0, strands=11, dome=90):
    """A weeping crown: a puffy dome from which slim locks of leaves hang in long soft curtains, short ones over long ones"""
    rng = np.random.default_rng(seed)
    rx, ry, rz = r
    top = crown(at, (rx * 1.04, ry * 1.04, rz * 1.12), seed, 9, 0.46, 0.12)
    out = [lighter(paint(top, OLIVE[0], top=OLIVE[1], low=OLIVE[2], sharp=80, patchy=0.05), dome)]
    hues = ("#6cc452", "#57b75c", "#86cf50", "#48b073")
    for i in range(strands):
        a = i * TAU / strands + rng.uniform(-0.1, 0.1)
        near = i % 2 == 0
        long = drop * (rng.uniform(0.74, 1.0) if near else rng.uniform(0.4, 0.66))
        k = 0.88 if near else 1.0
        m = lock(at, a, 0.66 if near else 0.74, (rx * k, ry * k, rz), long, rx * TAU / strands * (0.72 if near else 0.55), rng.uniform(0.0, 0.1), rng)
        m = paint(m, hues[(i * 3 + seed) % 4], top="#d6f277", sharp=80, patchy=0.04, seed=seed + i)
        down = np.clip((at[2] - m.V[:, 2]) / long, 0, 1)[:, None]
        m.C = m.C + (linear("#35a884") - m.C) * down * 0.6
        out.append(m)
    return merged(*out)


def gnarl(points, r0, r1, roots, reach, seed=0, tris=220, twist=0.5, deep=-3.0, extra=()):
    """A twisted trunk whose roots reach out and down into the water"""
    rng = np.random.default_rng(seed)
    P = curve(points, 10)
    k = np.linspace(0, 1, len(P))
    P[:, 0] += twist * r0 * np.sin(k * 7)
    P[:, 1] += twist * r0 * (np.cos(k * 7) - 1)
    parts = [tube(P, np.linspace(r0, r1, len(P)), 8)]
    for i in range(roots):
        a = i * TAU / roots + rng.uniform(-0.3, 0.3)
        o = np.array((math.cos(a), math.sin(a), 0))
        L = reach * rng.uniform(0.7, 1.1)
        side = np.array((-o[1], o[0], 0)) * L * rng.uniform(-0.2, 0.2)
        pts = [o * r0 * 0.3 + (0, 0, r0 * 2.4), o * L * 0.42 + (0, 0, r0 * 1.1), o * L * 0.8 + side + (0, 0, r0 * 0.25), o * L + side + (0, 0, deep)]
        parts.append(tube(curve(pts, 6), np.linspace(r0 * 0.6, r0 * 0.18, 6), 6))
    parts += list(extra)
    m = fused(parts, r0 * 0.15, 1)
    m = rough_(m, r0 * 0.8, r0 * 0.13, seed)
    return lighter(paint(m, BARK, top="#c08a58", low=BARK_LOW, moss=MOSS_TOP, mossy=0.72, sharp=60, seed=seed), tris)


def branch(a, b, r0, r1, sag=0.0):
    a, b = np.asarray(a, float), np.asarray(b, float)
    mid = (a + b) / 2 + (0, 0, np.linalg.norm(b - a) * 0.18 - sag)
    return tube(curve([a, mid, b], 5), np.linspace(r0, r1, 5), 5)


def plank(a, b, wide, thick=0.3, bevel=0.06):
    """A board from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    long = np.linalg.norm(d)
    return box((0, 0, 0), (wide, long, thick), bevel).moved((a + b) / 2, (math.degrees(math.asin(d[2] / long)), 0, math.degrees(math.atan2(-d[0], d[1]))))


def post(m, a, b, r, colour=WOOD, low=WOOD_LOW, sides=5):
    m.add(tube([a, b], [r, r * 0.8], sides), colour, low=low)


def hatroof(at, rx, ry, tall, seed=0, sides=9):
    """A heavy thatched hat that hangs over the walls and sags"""
    m = lathe([(0, 0.2), (1.0, -0.06), (1.03, 0.08), (0.66, 0.36), (0.36, 0.72), (0.14, 1.08), (0, 1.14)], sides=sides)
    a = np.arctan2(m.V[:, 1], m.V[:, 0])
    out = np.hypot(m.V[:, 0], m.V[:, 1])
    m.V[:, 2] -= 0.08 * np.cos(a * 2) * out**2 + 0.05 * np.sin(a * 5 + seed) * out
    return rough_(m.moved(at, (0, 0, seed * 37), (rx, ry, tall)), rx * 0.6, rx * 0.05, seed)


def thatch(m, mesh, colour=THATCH, tris=None):
    m.add(mesh, colour, top=THATCH_TOP, low=THATCH_LOW, moss=MOSS, mossy=0.86, sharp=70, tris=tris)


def lamp(m, at, r=0.5):
    m.glow(lathe([(0, -r), (r, 0), (r * 0.6, r), (0, r * 1.1)], at, 5), GOLD)
    m.add(lathe([(0, r), (r, r * 0.95), (0, r * 1.6)], at, 4), WOOD_LOW, patchy=0)


def folk(m, at, colour, size=1.0, hat=None):
    x, y, z = at
    m.add(lathe([(0, 0), (0.6, 0), (0.5, 1.2), (0.3, 1.7), (0, 1.75)], sides=5).moved(at, size=size), colour, low=WOOD_LOW, patchy=0)
    m.add(ball((x, y, z + 2.1 * size), 0.55 * size, 0), "#ffd3ad", patchy=0)
    if hat:
        m.add(lathe([(0, 0), (1.0, 0), (0.3, 0.5), (0, 0.9)], (x, y, z + 2.45 * size), 6).moved(size=1), hat, low=WOOD_LOW, patchy=0)


# ---- willows


def WillowTall(m):
    """40 tall: stands straight-ish, two crowns, curtains almost to the water"""
    m.add(gnarl([(0, 0, -1), (1.6, 0.4, 9), (-1.2, -0.4, 19), (0.6, 0.2, 28)], 3.0, 1.4, 6, 9.5, 1, 140, extra=[branch((0, 0, 19), (-9, 2, 26), 1.3, 0.6), branch((0.5, 0, 22), (8, -3, 25), 1.2, 0.6)]))
    m.add(weep((0.8, 0.3, 33), (13.5, 12.5, 6.5), 28, 3, 15, 90))
    m.add(weep((-10, 2.5, 27.5), (7.5, 7, 3.8), 19, 5, 7, 45))
    m.add(weep((9, -3.5, 26), (6.5, 6.5, 3.4), 16, 8, 6, 45))
    m.shaded = 0.4
    m.tris = 890


def WillowBent(m):
    """28 tall: leans far out over the water and trails its leaves in it"""
    m.add(gnarl([(0, 0, -1), (0.5, 2.5, 7), (0, 8, 13.5), (-0.5, 13, 18)], 2.3, 1.1, 5, 7.5, 4, 120, twist=0.35, extra=[branch((0.3, 5, 11), (5, 2, 17.5), 1.0, 0.5)]))
    m.add(weep((-0.5, 14, 21.5), (10.5, 10, 5), 20, 11, 13, 80))
    m.add(weep((5.5, 1.5, 20), (6.5, 6.5, 3.6), 14, 14, 6, 45))
    m.shaded = 0.4
    m.tris = 650


def Mother(m):
    """The Weeping Mother, 130 tall: the tiny people live in her trunk"""
    spine = [(0, 0, -5), (7, -3, 24), (-3, 2, 50), (-20, -4, 72), (-14, -2, 98)]
    crowns = [((-10, -2, 106), (30, 28, 13), 64, 13, 120), ((36, -14, 88), (19, 18, 9), 54, 7, 50), ((18, 27, 98), (20, 19, 9), 52, 7, 50), ((-52, 12, 91), (21, 20, 10), 58, 7, 50), ((-30, -31, 84), (18, 18, 8.5), 48, 7, 50)]
    arms = [branch(spine[2 if i < 3 else 3], c[0], 5.2, 2.4, 2) for i, c in enumerate(crowns) if i > 0]
    hollow = [ball((2, 8, 20), (5, 4, 6), 2)]  # a swelling where the door is
    m.add(gnarl(spine, 12.5, 5.5, 8, 30, 7, 360, twist=0.45, deep=-6, extra=arms + hollow))
    for i, (at, r, drop, strands, core) in enumerate(crowns):
        m.add(weep(at, r, drop, 20 + i, strands, core))
    # Door, windows, a balcony and a stair of fungus
    m.add(box((3.5, 13.2, 8), (4.2, 1.2, 7), 0), "#d9604a", low="#a8412f", patchy=0.05)
    m.glow(box((3.5, 13.9, 9.5), (1.4, 0.5, 1.6), 0), GOLD)
    for x, y, z, t in ((10.5, 8.5, 27, -50), (-2.5, 10.8, 38, 15), (-10.5, 6.5, 52, 40), (11.5, -7, 34, -120), (-13, -9, 60, 150)):
        m.add(box((x, y, z), (4.2, 1.6, 5.4), 0, (0, 0, t)), WOOD, low=WOOD_LOW)
        out = np.array((-math.sin(math.radians(t)), math.cos(math.radians(t)), 0)) * 0.5
        m.glow(box((x + out[0], y + out[1], z), (2.8, 1.2, 4), 0, (0, 0, t)), GOLD)
        m.add(box((x + out[0] * 2.4, y + out[1] * 2.4, z - 2.9), (5.4, 2.2, 0.6), 0, (0, 0, t)), PLANK, low=WOOD)
    for i in range(6):
        p = ring(i, 14, 13.5 - i * 0.3, 2.5 + i * 1.9, 0.5)
        m.add(lathe([(0, -0.6), (2.7, 0), (0, 0.9)], p, 6), "#f0b45a", top="#ffd98a", low="#c98a3f")
    # Lanterns on long strings
    for i, (x, y, long) in enumerate(((22, 14, 34), (-30, 20, 26), (-24, -22, 30), (26, -20, 22), (-48, 4, 40))):
        top = 82 - i * 2
        m.add(tube([(x, y, top), (x, y, top - long)], 0.22, 3, False), WOOD_LOW, patchy=0)
        lamp(m, (x, y, top - long - 1.6), 2.0)
    m.shaded = 0.4
    m.tris = 1390


# ---- the tiny people


def StiltHouse(m):
    """Its floor is at 0; the stilts go down 9 into the water. 6.4 wide"""
    for i, (x, y) in enumerate(((-2.3, -2.1), (2.3, 2.1), (-2.3, 2.1), (2.3, -2.1))):
        post(m, (x * 1.25 + 0.2 * (i - 1.5), y * 1.25, -9), (x, y, 0.1), 0.42)
    m.add(tube([(-2.9, 2.6, -4.5), (2.9, -2.6, -1.2)], 0.2, 4), WOOD, low=WOOD_LOW)
    deck = box((0, 0, 0), (6.6, 5.8, 0.5), 0)
    deck.V[:, 2] += 0.12 * np.sin(deck.V[:, 0] * 1.3)
    m.add(deck, PLANK, top="#f0cd92", low=WOOD)
    walls = bent(rough_(fine(box((0, -0.3, 1.75), (4.1, 3.5, 3.2), 0.35), 0.5), 2.0, 0.12, 1), 0.3, 3.4)
    m.add(walls, PLASTER, top="#fff6dc", low="#d3c08e", tris=60, sharp=50)
    for x in (-2.05, 2.05):
        m.add(box((x + 0.1, 1.42, 1.7), (0.34, 0.3, 3.3), 0, (0, 4, 0)), WOOD, low=WOOD_LOW)
    m.add(box((0.1, 1.45, 3.1), (4.3, 0.3, 0.34), 0), WOOD)
    m.add(box((-0.9, 1.5, 1.1), (1.2, 0.2, 2.1), 0), "#2fa39a", low="#217a78")
    m.glow(box((1.0, 1.5, 1.9), (1.0, 0.16, 1.1), 0), GOLD)
    m.glow(box((2.2, -0.4, 1.9), (0.16, 1.0, 1.0), 0), GOLD)
    thatch(m, hatroof((0.25, -0.3, 3.1), 3.7, 3.3, 3.1, 2), tris=110)
    m.add(tube([(1.3, -1, 5.2), (1.4, -1, 6.6)], [0.36, 0.3], 5), WET, low=WET_LOW)
    # rail and a ladder down to the boat
    for x in (-3.1, 3.1):
        post(m, (x, 2.7, 0), (x * 1.03, 2.75, 1.5), 0.13, sides=4)
    m.add(tube(curve([(-3.2, 2.75, 1.45), (0, 2.8, 1.15), (3.2, 2.75, 1.45)], 5), 0.08, 3, False), "#f0dca8", patchy=0)
    for x in (-0.45, 0.45):
        post(m, (-2.2 + x, 3.3, -5), (-2.2 + x, 2.95, 0.3), 0.1, sides=3)
    for z in (-4, -2.8, -1.6, -0.4):
        m.add(box((-2.2, 3.12 - z * 0.07 - 0.26, z), (1.0, 0.16, 0.16), 0), PLANK)
    m.shaded = 0.4
    m.tris = 350


def Walkway(m):
    """12 long along Y, hanging between its two ends; stretch it along Y"""
    for i in range(6):
        y0, y1 = -6 + i * 2, -4 + i * 2
        sag = lambda y: -0.6 * (1 - (y / 6) ** 2)
        m.add(plank((0.12 * (-1) ** i, y0 - 0.05, sag(y0)), (0.1 * (-1) ** (i + 1), y1 + 0.05, sag(y1)), 2.0, 0.26, 0), PLANK if i % 2 else "#c6935a", top="#f0cd92", low=WOOD)
    post(m, (1.15, 0, -7), (1.2, 0, 1.6), 0.3)
    m.add(tube(curve([(1.1, -6, 1.9), (1.2, -3, 1.45), (1.2, 0, 1.5), (1.2, 3, 1.45), (1.1, 6, 1.9)], 7), 0.1, 3, False), "#f0dca8", patchy=0)
    m.tris = 3000
    m.shaded = 0.35


def Lantern(m):
    """A crooked post with a lantern, 12 tall"""
    m.add(tube(curve([(0, 0, -1), (0.5, 0, 5), (0.2, 0, 9), (1.2, 0, 12)], 6), np.linspace(0.75, 0.4, 6), 5), WOOD, low=WOOD_LOW, moss=MOSS, mossy=0.8)
    m.add(tube(curve([(1.0, 0, 11.4), (3.2, 0, 12.4), (4.6, 0, 11.2)], 4), 0.3, 4), WOOD, low=WOOD_LOW)
    m.add(tube([(4.5, 0, 11.2), (4.5, 0, 10.2)], 0.07, 3, False), WOOD_LOW, patchy=0)
    lamp(m, (4.5, 0, 9.4), 0.9)
    m.tris = 3000
    m.shaded = 0.3


def Raft(m):
    """Where one pays for the fair wheel: a raft with a striped booth and three who wait. 15 long along X"""
    for i in range(4):
        y = -3.3 + i * 2.2
        m.add(tube([(-7.5 + 0.4 * (i % 2), y, 0.3), (7.5 - 0.5 * (i % 3), y, 0.36)], 1.15, 4), WOOD if i % 2 else "#bb834c", top=PLANK, low=WOOD_LOW)
    booth = lathe([(0, 0.7), (2.5, 0.7), (2.3, 4.6), (0, 4.6)], (-4.5, 0, 0), 8)
    stripe = (np.floor(np.arctan2(booth.V[:, 1], booth.V[:, 0] + 4.5) / (TAU / 8) + 0.01) % 2).astype(bool)
    red, cream = paint(booth, RED, low="#b8402f"), paint(booth, CREAM, low="#dccfa8")
    red.C[stripe] = cream.C[stripe]
    m.add(red)
    m.add(box((-4.5, 2.2, 3.2), (1.8, 0.4, 1.4), 0), WOOD_LOW, patchy=0)
    m.add(hatroof((-4.5, 0, 4.5), 3.5, 3.5, 2.2, 3, 6), CREAM, top="#fffaea", low="#dccfa8", sharp=70)
    lamp(m, (-4.5, 0, 7.3), 0.8)
    for i, c in enumerate(("#ffc53d", "#3f9fe0", "#5cc98a")):
        folk(m, (-0.6 + i * 2.3, 0.4 * (-1) ** i, 0.9), c, 0.95, (THATCH, RED, None)[i])
    post(m, (6.6, 3.4, -3), (6.8, 3.5, 4.2), 0.3)
    m.shaded = 0.45
    m.tris = 270


# ---- the drowned mill


def Mill(m):
    """Its stone foot is 21 wide and 18 deep, the ridge at 42; the front with the door looks to +Y. It is placed sunk and tilted"""
    foot = [box((0, 0, 8), (21, 18, 18), 1.6, segments=2), box((-9.8, 8.4, 8.5), (3.4, 3.4, 17), 0.8), box((9.8, 8.4, 8.5), (3.4, 3.4, 17), 0.8)]
    skin, joint = stones(fine(fused(foot, 0.5), 0.5), 4.4, crack=0.26, bulge=0.12, seed=3)
    m.add(skin, WET, top=WET_TOP, low=WET_LOW, moss=MOSS_TOP, joint=joint, sharp=50, tris=340)
    m.add(rough_(fine(box((0, 0, 23.6), (20, 17, 13), 0.7), 1.6), 6, 0.3, 2), PLASTER, top="#fff6dc", low="#d3c08e", tris=70, sharp=50)
    for z, w in ((17.4, 22), (30, 21.6)):
        m.add(box((0, 0, z), (w, w - 3, 1.5), 0), WOOD, top="#c98f58", low=WOOD_LOW, moss=MOSS, mossy=0.8)
    for x in (-9.8, -3.2, 3.2, 9.8):
        m.add(box((x, 8.5, 23.6), (1.2, 1, 12.6), 0, (0, 2 * (x > 0), 0)), WOOD, low=WOOD_LOW)
    m.add(box((-6.5, 8.5, 23.6), (7.4, 0.8, 1.0), 0, (0, -52, 0)), WOOD, low=WOOD_LOW)
    # somebody left the light on
    m.glow(box((0, 8.62, 24), (4, 0.5, 5), 0), GOLD)
    m.add(box((0, 9.0, 24), (0.45, 0.5, 5.2), 0), WOOD_LOW, patchy=0)
    m.add(box((0, 9.0, 24), (4.2, 0.5, 0.45), 0), WOOD_LOW, patchy=0)
    m.add(box((0, 9.5, 21.1), (5.2, 1.8, 0.7), 0), WOOD, top=PLANK)
    m.glow(box((9.95, -2, 24.4), (0.5, 3.2, 4), 0), GOLD)
    m.add(box((4.5, 9.3, 7), (5.4, 0.9, 9), 0), "#d9604a", low="#a8412f")
    m.add(box((4.5, 9.6, 12), (6.8, 1.8, 1.0), 0), WOOD_LOW)
    # roof: gables, a ridge, planks with holes where rafters show
    for y in (-8.2, 8.2):
        m.add(sheet([(-10.4, y, 30.4), (10.4, y, 30.4), (0, y, 41.6)], [(0, 1, 2)], 0.9), "#b98350", low=WOOD)
    m.add(tube([(0, -11.5, 42.2), (0, 0, 41.7), (0, 11.5, 42.4)], 0.9, 5), WOOD_LOW, moss=MOSS, mossy=0.7)
    rng = np.random.default_rng(5)
    for side in (-1, 1):
        for i in range(5):
            y = -8 + i * 4
            gone = (side == -1 and i == 2) or (side == 1 and i == 3)
            reach = 0.55 if side == -1 and i == 1 else 1.0
            a = np.array((0, y, 42.4))
            b = a + np.array((side * 13.4, rng.uniform(-0.3, 0.3), -12.4)) * reach
            if gone:
                m.add(tube([a, b], 0.35, 4), WOOD_LOW, patchy=0)
                continue
            p = box((0, 0, 0), (np.linalg.norm(b - a), 3.9, 0.9), 0).moved((a + b) / 2 + (0, 0, rng.uniform(0.3, 0.7)), (0, side * 42.8, 0))
            m.add(p, "#e8603f" if i % 2 else "#d64f3a", top="#ff8a62", low="#b04330", moss=MOSS, mossy=0.93, sharp=30)
    m.add(rough_(box((5, -5, 41), (4, 4, 12), 0.6, segments=2), 2.5, 0.25, 1), WET, top=WET_TOP, low=WET_LOW, moss=MOSS_TOP, sharp=50)
    m.add(box((5, -5, 47.2), (5.2, 5.2, 1.3), 0, (0, 6, 0)), WET_LOW, top=WET, moss=MOSS_TOP)
    # a string of pennants from the chimney to the top of the wheel
    a, b = np.array((5, -5, 47.8)), np.array((-15.5, 0, 30.5))
    line = curve([a, (a + b) / 2 - (0, 0, 4), b], 8)
    m.add(tube(line, 0.12, 3, False), CREAM, patchy=0)
    for i, p in enumerate(line[1:-1]):
        m.add(sheet([p + (-0.9, 0, 0), p + (0.9, 0, 0), p + (0, 0.2, -2.6)], [(0, 1, 2)], 0.08), (RED, GOLD, "#4fb4e8", CREAM)[i % 4], patchy=0)
    m.shaded = 0.4
    m.tris = 760


def FairWheel(m):
    """The mill's wheel, stopped: its hub is at 0, 0, 0 and its axle lies along X. The tiny people ride in baskets on it"""
    R = 13.5
    for x in (-2.3, 2.3):
        m.add(lathe([(R + 0.8, -0.45), (R + 0.8, 0.45), (R - 0.9, 0.45), (R - 0.9, -0.45), (R + 0.8, -0.45)], (x, 0, 0), 12, (0, 90, 0)), WOOD, top="#c98f58", low=WOOD_LOW, moss=MOSS, mossy=0.7, sharp=30)
    m.add(tube([(-3.8, 0, 0), (6.5, 0, 0)], 1.5, 7), WOOD_LOW, top=WOOD)
    for i in range(10):
        a = i * TAU / 10 + 0.2
        c = np.array((0, math.cos(a), math.sin(a)))
        m.add(box((0, 0, 0), (5, 0.7, 3.4), 0).moved(c * (R + 0.7), (math.degrees(a) - 90, 0, 0)), MOSS if i % 4 == 1 else PLANK, top="#f0cd92", low=WOOD)
        if i < 5:
            m.add(box((0, 0, 0), (0.9, 0.9, R * 2), 0).moved((0, 0, 0), (math.degrees(a) - 90, 0, 0)), WOOD_LOW, top=WOOD)
        if c[2] * R > -1:
            rim = c * (R + 1)
            hue = (RED, "#ffc53d", "#4fb4e8", "#5cc98a", CREAM)[i % 5]
            m.add(tube([rim, rim - (0, 0, 2.2)], 0.08, 3, False), CREAM, patchy=0)
            m.add(lathe([(0, -4.6), (1.5, -4.6), (2.1, -2.2), (0, -3.0)], rim, 6), hue, low=WOOD_LOW, sharp=50)
            m.add(lathe([(0, 0), (0.55, 0), (0, 1.8)], rim + (0.3, 0.2, -4.2), 4), "#ffd3ad", low="#3f9fe0", patchy=0)
            m.glow(ball(rim + (0, 0, -5.4), 0.7, 0), GOLD)
    m.shaded = 0.4
    m.tris = 450


# ---- things of giants


def Boot(m):
    """The old boot: the toe looks to +Y, the shaft stands at y = -6, 20 tall. Somebody lives in it"""
    sole = fused([box((0, 2.5, 1.1), (11, 18, 2.2), 0), drum((0, 11.5, 0), 5.5, 2.2, sides=14), drum((0, -6.5, 0), 5.9, 2.8, sides=14)], 0.5)
    m.add(sole, "#8a6a4c", top="#a98a66", low="#6a4d36", moss=MOSS, mossy=0.8, tris=90, sharp=50)
    shaft = bent(lathe([(0, 2), (5.3, 2), (5.5, 6), (5.0, 11), (5.3, 15), (5.9, 18.5), (0, 18.5)], (0, 0, 0), 14), 0.0, 18)
    shaft.V[:, 1] += -6 + 1.3 * np.sin(shaft.V[:, 2] * 0.3)  # it slouches
    upper = fused([shaft, ball((0, 3, 5.4), (4.9, 9.4, 4.0), 3), ball((0, 10.8, 4.6), (5.1, 5.2, 3.6), 3), ball((0, -3, 8.2), (4.6, 5, 5), 2)], 0.45)
    upper = rough_(upper, 3.5, 0.3, 4)
    skin = paint(upper, "#c47a44", top="#e09a5e", low="#95552f", moss=MOSS, mossy=0.82, sharp=70)
    cap = np.clip((upper.V[:, 1] - 7.2) * 1.5, 0, 1) * np.clip((8 - upper.V[:, 2]) * 0.8, 0, 1)
    skin.C = skin.C * (1 - 0.42 * cap)[:, None]
    m.add(skin, tris=230)
    top = np.array((0, -6 + 1.3 * math.sin(18.5 * 0.3), 18.5))
    m.add(lathe([(5.0, -1.6), (6.6, -1.7), (6.4, 0.6), (4.9, 0.6)], top, 9, (4, 0, 0)), "#f6e3b0", top="#fff3cf", low="#d0b57c", sharp=60)
    m.add(lathe([(0, 0.1), (4.95, 0.3), (0, 0.11)], top, 10), "#4a3222", patchy=0)
    # tongue and laces
    m.add(sheet([(-2.4, -1.5, 11), (2.4, -1.5, 11), (2.8, 0.6, 19.5), (-2.8, 0.6, 19.5)], [(0, 1, 2, 3)], 0.8), "#a8623a", top="#c47a44")
    rows = [(7.4, 10.2), (4.6, 10.3), (1.8, 10.8), (0.1, 13.0), (-0.3, 15.6)]
    lace = "#f6e3b0"
    for (y0, z0), (y1, z1) in zip(rows, rows[1:]):
        for s in (-1, 1):
            m.add(tube([(s * 2.5, y0, z0 - abs(s) * 1.2), (0, (y0 + y1) / 2 + 0.5, (z0 + z1) / 2 + 0.3), (-s * 2.5, y1, z1 - 1.2)], 0.3, 3, False), lace, patchy=0)
    for s in (-1, 1):
        m.add(tube(curve([(0, 0.4, 16), (s * 3.8, 1.6, 17.4), (s * 3.4, 1.8, 14.8), (0, 0.5, 15.8)], 6), 0.3, 3, False), lace, patchy=0)
    m.add(tube(curve([(2.4, 0.3, 15.6), (6.4, 1.2, 9), (7, 2.2, 0.2), (8.5, 4, 0.2)], 7), 0.26, 3, False), lace, low="#d0b57c", patchy=0)
    # somebody lives here: windows, a door with a porch roof and steps, a chimney pipe
    for s in (-1, 1):
        for y, z in ((-6.2, 9.5), (-5.6, 13.8)):
            m.add(box((s * 5.15, y, z), (0.7, 1.9, 2.3), 0), WOOD_LOW, patchy=0)
            m.glow(box((s * 5.35, y, z), (0.6, 1.3, 1.7), 0), GOLD)
        m.add(box((s * 5.6, -6.2, 10.9), (1.1, 2.4, 0.4), 0, (0, s * 14, 0)), RED, low="#b8402f")
    m.add(box((-4.85, 1, 4.3), (0.6, 2, 3), 0), RED, low="#b8402f")
    m.add(box((-5.5, 1, 6.2), (1.9, 3, 0.4), 0, (0, -14, 0)), "#f6e3b0", low="#d0b57c")
    for i in range(3):
        m.add(box((-6 - i * 0.9, 1, 2.0 - i * 0.7), (0.95, 2.2, 0.6), 0), PLANK, low=WOOD)
    m.add(tube(curve([(3.6, -8, 17), (5.6, -9.5, 20), (5.6, -9.5, 23)], 4), 0.5, 5), WET_LOW, top=WET)
    # a small garden in the top
    for i, (x, y, r) in enumerate(((1.5, -1.5, 1.6), (-2, 0.5, 1.2), (0.5, 2, 1.0))):
        m.add(ball(top + (x, y, 0.9), (r, r, r * 0.8), 1), OLIVE[0], top=OLIVE[1], low=OLIVE[2], sharp=80)
    m.shaded = 0.4
    m.tris = 680


def FrogBody(m):
    """A frog of stone, asleep: 16 wide, looks to +Y. Its head is a model of its own, because it lifts when it wakes"""
    parts = [ball((0, -2, 4.4), (6.6, 7.2, 5.6), 3)]
    for s in (-1, 1):
        parts += [ball((s * 6.1, -1.5, 3.0), (3.0, 5.0, 3.7), 2), ball((s * 7.2, 3.4, 0.8), (1.9, 3.2, 1.2), 2), ball((s * 3.8, 5.6, 2.2), (1.6, 2.2, 3.2), 2), ball((s * 4.3, 8.2, 0.7), (2.2, 2.0, 0.9), 2)]
    skin, joint = stones(fine(fused(parts, 0.4, 2), 0.4), 4.4, crack=0.12, bulge=0.07, seed=2)
    m.add(skin, "#a9c78c", top="#d6e8b0", low="#6f9f78", moss=MOSS_TOP, mossy=0.75, joint=joint, sharp=55, tris=280)
    m.shaded = 0.4


def FrogHead(m):
    """Belongs on FrogBody, at the same foot; the eyes are balls of the deed's"""
    parts = [ball((0, 3.6, 8.6), (5.4, 5.2, 3.5), 3)] + [ball((s * 3.0, 4.2, 11.4), 2.0, 2) for s in (-1, 1)]
    head = fused(parts, 0.32, 1)
    ahead = head.V[:, 1] > 3.5
    lip = 7.7 + 0.05 * head.V[:, 0] ** 2
    head.V[:, 1] -= np.where(ahead, 0.9 * np.exp(-((head.V[:, 2] - lip) ** 2) / 0.12), 0)
    skin = paint(head, "#b4d090", top="#def0b4", low="#e8edc4", moss=MOSS_TOP, mossy=0.8, sharp=65)
    line = np.where(ahead, np.exp(-((head.V[:, 2] - lip) ** 2) / 0.16), 0)[:, None]
    skin.C = skin.C + (linear("#4a6b48") - skin.C) * line * 0.85
    m.add(skin, tris=220)
    for s in (-1, 1):
        m.add(ball((s * 1.0, 8.75, 9.4), 0.28, 0), "#4a6b48", patchy=0)
    m.shaded = 0.25


def Blob(m):
    """A lump 2 across, white, to be tinted: lumps of clay, eyelids, throats, puffs of smoke"""
    m.add(rough_(ball(r=1, detail=2), 0.9, 0.12, 4), "#ffffff", low="#dcdcdc", sharp=85, patchy=0)
    m.shaded = 0


def Bricks(m):
    """Five new bricks, crossed. 8 wide"""
    for x, y, z, t in ((0, -1.1, 0.8, 0), (0.2, 1.1, 0.8, 4), (0.5, 0, 2.4, 32)):
        m.add(box((x, y, z), (7.6, 2.0, 1.5), 0, (0, 0, t)), "#ee7146", top="#ff9a6a", low=CLAY_LOW)
    m.shaded = 0.4


def Picker(m):
    """A herb picker with a basket on the back; the hat is one of WorldHomeFolk"""
    folk(m, (0, 0, 0), CREAM, 1.3)
    m.add(lathe([(0, 0), (0.7, 0.1), (0.9, 1.2), (0, 1.1)], (0, -0.9, 0.9), 5), PLANK, low=WOOD)
    m.add(ball((0, -0.9, 2.1), (0.8, 0.8, 0.5), 0), OLIVE[0], patchy=0)
    m.shaded = 0.2


def Parasol(m):
    """An umbrella 11 across on a stick 10 tall, white and grey panels, to be tinted"""
    top = lathe([(0, 8.9), (3.2, 8.3), (5.5, 6.9), (5.6, 7.1), (3.3, 8.7), (0, 9.3)], sides=8)
    a = np.floor((np.arctan2(top.V[top.T].mean(1)[:, 1], top.V[top.T].mean(1)[:, 0]) % TAU) / (TAU / 8))
    m.add(cut(top, a % 2 == 0), "#ffffff", patchy=0, sharp=50)
    m.add(cut(top, a % 2 == 1), "#ffe9b8", patchy=0, sharp=50)
    m.add(tube([(0, 0, -1), (0, 0, 10)], [0.22, 0.16], 4), PLANK, low=WOOD)
    m.shaded = 0.2


def Umbrella(m):
    """Somebody's umbrella, stuck in the mud and still open: 66 tall, 78 across. It is placed leaning"""
    top = lathe([(0, 60.4), (21, 56.8), (38.3, 49.3), (39, 50), (31, 55), (17, 59.6), (0, 62)], sides=16)
    a = np.arctan2(top.V[:, 1], top.V[:, 0])
    out = np.hypot(top.V[:, 0], top.V[:, 1]) / 39
    between = (1 - np.cos(a * 8)) / 2
    top.V[:, :2] *= (1 - 0.07 * between * out**2)[:, None]
    top.V[:, 2] -= 3.2 * between * out**2 - 1.2 * np.sin(a * 3 + 1) * out**2
    mid = top.V[top.T].mean(1)
    panel = np.floor((np.arctan2(mid[:, 1], mid[:, 0]) % TAU) / (TAU / 8)).astype(int)
    for p in range(8):
        cloth = cut(top, panel == p)
        m.add(cloth, RED if p % 2 else CREAM, top="#ff7a5c" if p % 2 else "#fffaea", low="#b8402f" if p % 2 else "#e0d2a8", moss=MOSS, mossy=0.93, sharp=60, patchy=0.2, seed=p)
    m.add(tube(curve([(0.5, 0, -6), (0, 0, 20), (-0.6, 0, 45), (0, 0, 63)], 6), np.linspace(2.7, 1.7, 6), 7), WOOD, top="#c98f58", low=WOOD_LOW, moss=MOSS, mossy=0.8)
    for i in range(8):
        r = ring(i, 8, 36.5, 50.2)
        m.add(tube([(0, 0, 45), r], [0.5, 0.3], 3, False), WOOD_LOW, patchy=0)
        m.add(lathe([(0, -1.2), (1.1, 0), (0, 1.2)], ring(i, 8, 39.2, 49.3), 3), GOLD, low="#e0a030", patchy=0)
    m.add(lathe([(0, 61.5), (2.6, 62), (1.2, 64), (1.6, 65.5), (0, 67)], sides=6), "#ffc53d", low="#e0a030", patchy=0)
    m.add(rock((0, 0, -0.5), (13, 12, 5), 3, detail=2), "#8f7350", top="#b0905f", low=WET_LOW, moss=MOSS, mossy=0.75, tris=60)
    for i, (ang, long) in enumerate(((2.6, 18), (3.6, 23), (4.5, 14))):
        p = np.array((33 * math.cos(ang), 33 * math.sin(ang), 50.5))
        m.add(tube([p, p - (0, 0, long)], 0.2, 3, False), WOOD_LOW, patchy=0)
        lamp(m, p - (0, 0, long + 1.5), 1.8)
    m.shaded = 0.4
    m.tris = 700


# ---- water and ground


def PoolRim(m):
    """The wet stones and mud around a pool or puddle of radius 10; the water is a disc at 0"""
    rng = np.random.default_rng(4)
    n = 8
    for i in range(n):
        a = i * TAU / n + rng.uniform(-0.15, 0.15)
        r = 10.2 + rng.uniform(-0.5, 0.9)
        w = rng.uniform(4.6, 7.4)
        s = rock((r * math.cos(a), r * math.sin(a), rng.uniform(-0.2, 0.3)), (w, rng.uniform(2.6, 3.6), rng.uniform(1.6, 3.0)), i, 9, 1).moved((0, 0, 0))
        c = np.array((r * math.cos(a), r * math.sin(a), 0))
        s.V = (s.V - c) @ rotation(0, 0, math.degrees(a) + 90).T + c
        m.add(s, WET, top=WET_TOP, low=WET_LOW, moss=MOSS_TOP, mossy=0.5, sharp=50, seed=i)
    m.tris = 110
    m.shaded = 0.4


def GlowBulbs(m):
    """What makes a pool shine: light under the water (radius 10) and bulb flowers at its edge"""
    water = lathe([(0, 0.32), (9.6, 0.24), (0, 0.2)], sides=12)
    m.glow(water, "#3fe0d0")
    m.glow(lathe([(0, 0.42), (4.6, 0.36), (0, 0.33)], (0.8, -0.6, 0), 9), "#aef5e0")
    for i, (a, tall) in enumerate(((0.7, 6.5), (2.9, 4.6), (4.6, 5.6))):
        root = ring(0, 1, 10.4, 0, a)
        tip = root + (math.cos(a + 2.6) * tall * 0.25, math.sin(a + 2.6) * tall * 0.25, tall)
        m.add(tube(curve([root - (0, 0, 0.5), (root + tip) / 2 + (0, 0, tall * 0.2), tip], 4), [0.3, 0.26, 0.2, 0.14], 3, False), OLIVE[0], low=OLIVE[2], patchy=0)
        m.glow(lathe([(0, -1), (0.75, -0.3), (0.55, 0.5), (0, 1.1)], tip - (0, 0, 0.2), 5).moved(size=1), "#bdffaa")
    m.shaded = 0.2
    m.tris = 30


def Mist(m):
    """Mist that lies low: 80 across, 3 thick; show it half through"""
    rng = np.random.default_rng(1)
    parts = [ball((0, 0, 0), (26, 20, 1.6), 2)]
    for i in range(6):
        a = i * 1.1 + rng.uniform(-0.3, 0.3)
        parts.append(ball((24 * math.cos(a), 18 * math.sin(a), rng.uniform(-0.3, 0.3)), (rng.uniform(12, 17), rng.uniform(8, 12), rng.uniform(1.0, 1.5)), 2))
    m.add(lighter(fused(parts, 1.0, 2), 90), "#f2fbf6", top="#f0f5ee", low="#d8f0ea", sharp=85, patchy=0.03)
    m.tris = 90
    m.shaded = 0.0


def Hump(m):
    """A hump of moss with a stone showing, 10 across"""
    h = fused([ball((0, 0, -1.2), (5, 4.6, 4), 2), ball((3, 1.5, -1), (3, 2.8, 2.6), 2), ball((-2.6, -2.2, -1), (2.8, 2.6, 2.4), 2)], 0.6, 2)
    m.add(h, MOSS, top=MOSS_TOP, low=MOSS_LOW, sharp=80, tris=70, patchy=0.2)
    m.add(rock((-3.6, 2.6, 0.5), (3, 2.6, 2.2), 2, 9, 1), WET, top=WET_TOP, low=WET_LOW, sharp=50)
    m.tris = 100
    m.shaded = 0.35


# ---- clay, herbs and rain


def Kiln(m):
    """A kiln round as a beehive, 18 across and 21 tall; its mouth looks to +Y"""
    body = lathe([(0, -1), (9, -1), (9.4, 3), (8.8, 8), (6.6, 12.5), (3.2, 15), (2.7, 16), (2.8, 20), (2.2, 20.3), (0, 20.3)], sides=12)
    body = fused([body, ball((0, 8.2, 2.6), (4.4, 2.6, 4.6), 2)], 0.6, 1)
    skin, joint = stones(fine(body, 0.5), 3.4, crack=0.09, bulge=0.05, seed=6)
    m.add(skin, CLAY, top="#f39a68", low=CLAY_LOW, moss=MOSS, mossy=0.9, joint=joint, crack="#8c4527", sharp=55, tris=230)
    m.add(lathe([(0, -3.4), (2.9, -2.4), (2.9, 1.6), (0, 3.2)], (0, 10.6, 3.2), 8, (90, 0, 0)).moved(size=(1, 0.14, 1)).moved((0, 9.3, 0)), "#5a2c1c", patchy=0)
    m.shaded = 0.4
    m.tris = 210


def YardFloor(m):
    """The brickyard's floor of fitted flagstones, 48 across, its top at 0, 5 thick"""
    slab = lathe([(0, -5), (23, -5), (24.2, -1.2), (23, 0), (0, 0)], sides=24)
    skin, joint = stones(fine(fused([slab], 0.9, 1), 0.8), 8, crack=0.05, bulge=0.02, seed=4)
    m.add(skin, "#f0dcae", top="#fbeac4", low="#c9ab78", joint=joint, crack="#b98a5c", sharp=50, tris=300)
    m.shaded = 0.25
    m.tris = 210


def Pots(m):
    """The week's work drying in rows, and the big pot that was too big for the kiln. 10 across"""
    rng = np.random.default_rng(2)
    cols = ("#ef8a55", "#4fb4e8", "#fff0cc")
    for i in range(6):
        s = rng.uniform(0.7, 1.2)
        tall = s * rng.uniform(1.5, 2.4)
        m.add(lathe([(0, 0), (s * 0.6, 0), (s, tall * 0.5), (s * 0.55, tall), (0, tall * 0.95)], ((i % 3) * 3 + 1, (i // 3) * 3 - 3, 0), 5), cols[(i + i // 3) % 3], low=CLAY_LOW, patchy=0.05)
    m.add(lathe([(0, 0), (2, 0), (2.8, 2.2), (1.5, 4.8), (2.0, 5.4), (0, 5.2)], (-5, 4, 0), 8, (0, 9, 0)), cols[1], top="#8fd4f5", low="#2f86b8", sharp=60)
    m.add(box((-5.5, -3, 0.9), (3.4, 2.2, 1.8), 0), CLAY_LOW, top=CLAY)
    m.add(box((-5.8, -3, 2.3), (2.2, 2, 1), 0, (0, 0, 17)), CLAY, low=CLAY_LOW)
    m.shaded = 0.4
    m.tris = 180


def Bowl(m):
    """A great clay bowl for the rain, 38 across, 9 tall, empty: the water is a disc of radius 16.4 at 8.2"""
    b = lathe([(0, 0), (16, 0), (19.6, 4.4), (20.2, 8.4), (18.6, 9.4), (16.6, 8.2), (15.4, 4.8), (0, 4.4)], sides=14)
    a = np.arctan2(b.V[:, 1], b.V[:, 0])
    b.V[:, 2] += 0.5 * np.sin(a * 3 + 1) * (b.V[:, 2] > 6)
    b = rough_(b, 6, 0.4, 3)
    m.add(b, CLAY, top="#f39a68", low=CLAY_LOW, moss=MOSS, mossy=0.93, sharp=60)
    band = lathe([(18.9, 3.3), (20.2, 4.2), (20.3, 5.6), (19.6, 5.7)], sides=14)
    m.add(band, CREAM, low="#e0d2a8", patchy=0.2)
    m.shaded = 0.4
    m.tris = 215


def HerbRack(m):
    """Herbs hung to dry on a line under a little roof, and a basket. 13 wide along X"""
    for s in (-1, 1):
        post(m, (s * 6, 0, -0.5), (s * 6.4, 0, 6.6), 0.32)
    m.add(tube(curve([(-6.3, 0, 5.2), (0, 0, 4.7), (6.3, 0, 5.2)], 5), 0.09, 3, False), "#f0dca8", patchy=0)
    roof = sheet([(-7.3, -1.9, 6.4), (0, -1.9, 6.1), (7.3, -1.9, 6.5), (-7.3, 1.4, 7.5), (0, 1.4, 7.2), (7.3, 1.4, 7.6)], [(3, 4, 1, 0), (4, 5, 2, 1)], 0.5)
    thatch(m, rough_(roof, 2, 0.12, 1))
    rng = np.random.default_rng(3)
    for i in range(6):
        long = rng.uniform(1.6, 2.8)
        x = -6.1 + (i + 1) * 1.75
        z = 5.2 - 0.5 * (1 - (x / 6.3) ** 2)
        m.add(lathe([(0, -long), (0.6, -long * 0.7), (0, 0)], (x, 0, z), 5, (rng.uniform(-8, 8), rng.uniform(-8, 8), 0)), ("#6cbf4e", "#a878e0", "#ffc53d", "#3fae7c")[i % 4], low=OLIVE[2], patchy=0.1)
    m.add(lathe([(0, 0), (1.2, 0), (1.6, 1.4), (1.4, 1.4), (0, 1.0)], (3, 4, 0), 7), PLANK, low=WOOD)
    m.add(ball((3, 4, 1.4), (1.25, 1.25, 0.8), 0), "#6cbf4e", top=OLIVE[1], patchy=0.1)
    m.shaded = 0.4
    m.tris = 165


def RainCatcher(m):
    """A big leaf on three legs that pours the rain into a barrel. 5 tall"""
    for i in range(3):
        post(m, ring(i, 3, 2.6, -0.5, 0.3), (0, 0, 5.2), 0.24, sides=4)
    leaf = lathe([(0, -0.25), (3.7, 0.35), (3.5, 0.6), (0, 0)], sides=10)
    a = np.arctan2(leaf.V[:, 1], leaf.V[:, 0])
    out = np.hypot(leaf.V[:, 0], leaf.V[:, 1])
    leaf.V[:, :2] *= (1 + 0.25 * np.cos(a) - 0.1 * np.cos(a * 5))[:, None]
    leaf.V[:, 2] += 0.12 * np.abs(np.sin(a * 2.5)) * out
    m.add(leaf.moved((0, 0, 5.3), (0, 17, 0)), OLIVE[0], top=OLIVE[1], low=OLIVE[2], sharp=60)
    barrel = lathe([(0, -0.3), (1.1, -0.3), (1.35, 1.0), (1.15, 2.2), (0, 2.1)], (3.6, 0, 0), 8)
    m.add(barrel, WOOD, top="#c98f58", low=WOOD_LOW)
    m.add(lathe([(0.95, 2.2), (0, 2.3)], (3.6, 0, 0), 8), "#3fc4d6", patchy=0)
    m.add(lathe([(1.2, 0.5), (1.42, 0.6), (1.42, 0.9), (1.2, 1.0)], (3.6, 0, 0), 8), WET_LOW, patchy=0)
    m.shaded = 0.4
    m.tris = 150
